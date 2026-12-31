# frozen_string_literal: true

module Htmseek
  module Enriching
    # What one enricher has to do in one collection, and how far it is
    class Work
      LOST = 3600 # seconds after which documents that were given to a job are given out again

      # How far an enricher is
      #
      # documents - how many it is for
      # done      - of these; waiting and failed likewise
      # said      - what was wrong the last time; nil: nothing
      Coverage = Data.define(:documents, :done, :failed, :said) do
        def waiting = documents - done - failed

        # @return [Integer] of a hundred, never rounded up to all
        def percent = documents.zero? ? 0 : done * 100 / documents

        # @return [String] such as "3 of 4 documents, 1 waiting"
        def to_s
          rest = { waiting:, failed: }.select { |_, count| count.positive? }.map { |state, count| "#{count} #{state}" }
          [ "#{done} of #{documents} document#{"s" unless documents == 1}", *rest ].join(", ")
        end
      end

      attr_reader :collection, :enricher, :reason

      # @param collection [::Collection]
      # @param enricher [Class]
      # @param reason [String] why it runs here
      def initialize(collection, enricher, reason)
        @collection = collection
        @enricher   = enricher
        @reason     = reason
      end

      # @return [EnricherInfo]
      def about = enricher.about

      # @return [Sequel::Dataset] the documents it is for: those that are in the memory
      def documents
        kinds = about.kinds
        all   = @collection.documents_dataset.live.where(id: ::Version.where(current: true).select(:document_id))
        kinds ? all.where(kind: kinds) : all
      end

      # @return [Sequel::Dataset] those that need it now
      def due(now = Time.now)
        settled = rows.exclude(state: "waiting").or(Sequel.&({ enricher: about.name }, Sequel[:next_at] > now))
        documents.exclude(id: settled.select(:document_id))
      end

      # Takes what is due, so that nobody else does. A batch has documents of one
      # source only, as a source may have settings of its own.
      #
      # @return [Array<Array<Integer>>] the numbers of the documents of each batch
      def take(now: Time.now)
        ids     = Memory::Store.new(@collection).alone { ::Enrichment.claim(about.name, due(now).order(:id).select_map(:id), again_at: now + LOST, now:) }
        sources = ::Listing.where(document_id: ids).group(:document_id).select_hash(:document_id, Sequel.function(:min, :source_id).as(:source_id))
        ids.sort.group_by { sources[it] }.values.flat_map { it.each_slice(about.batch).to_a }
      end

      # Has it asked again about every document, whatever it said
      #
      # @return [Integer] how many
      def restart = rows.where(document_id: documents.select(:id)).ask_again

      # @return [Coverage]
      def coverage
        here   = rows.where(document_id: documents.select(:id))
        counts = here.group_and_count(:state).as_hash(:state, :count)
        said   = here.exclude(error: nil).reverse(:updated_at, :id).get(:error)
        Coverage.new(documents: documents.count, done: counts.fetch("done", 0), failed: counts.fetch("failed", 0), said:)
      end

      private

      def rows = ::Enrichment.where(enricher: about.name)
    end
  end
end
