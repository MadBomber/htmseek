# frozen_string_literal: true

module Htmseek
  module Enriching
    # Asks an enricher about some documents, and writes down what it says.
    class Batch
      PAUSE = 3600 # seconds until the next try, when nothing can be asked now

      # @param work [Work]
      # @param document_ids [Array<Integer>]
      def initialize(work, document_ids)
        @work      = work
        @name      = work.about.name
        waiting    = ::Enrichment.waiting.where(enricher: @name, document_id: document_ids).select(:document_id)
        @documents = work.documents.where(id: waiting).order(:id).all
        @versions  = current_versions
      end

      # @return [StandardError, nil] what went wrong. It is written down with the documents.
      def call
        ask if @documents.any?
      rescue Unavailable => e
        put_off(rows, PAUSE, error: ::Enrichment.short(e.message))
        e
      rescue StandardError => e
        rows.all.each { it.failed(e) } unless HTM::Jobs::Failure.outage?(e) # then they are given out again
        e
      end

      # @return [Array<Stored>] the documents as an enricher gets them
      def stored
        texts = ::Version.where(id: @versions.values).select_hash(:document_id, :text)
        @documents.map { it.stored(texts[it.id]) }
      end

      # The settings of its plugin, with the values that the documents' source has of its own
      #
      # @return [Hash]
      def settings
        section = Htmseek.registry.settings_of(@work.enricher) or return {}
        name    = section.name
        source  = ::Source.first(id: @documents.first.all_source_ids.first)
        source&.kind == name ? source.settings : Settings.section(name, source:)
      end

      private

      # What was said is written down also when it broke off
      #
      # @return [StandardError, nil]
      def ask
        asking   = Asking.new(@work.enricher.new(settings))
        problems = asking.problems
        begin
          asking.about(stored)
        ensure
          done(rows(asking.idle))
          problems.each { |id, error| blame(id, error) }
          write(asking.answers)
        end
        problems.values.last
      end

      # @param id [Integer] of the document that something is wrong with
      def blame(id, error) = rows([ id ]).all.each { it.failed(error) }

      def done(rows, now = Time.now) = rows.update(state: "done", done_at: now, error: nil, updated_at: now)

      # @param pause [Integer] seconds
      def put_off(rows, pause, now: Time.now, **more) = rows.update(next_at: now + pause, **more, updated_at: now)

      def current_versions = ::Version.where(document_id: @documents.map(&:id), current: true).select_hash(:document_id, :id)

      # @return [Sequel::Dataset] what is still to be done of the batch
      def rows(ids = @documents.map(&:id)) = ::Enrichment.waiting.where(enricher: @name, document_id: ids)

      # Nothing is written of a document that has another text by now: it is asked about again
      #
      # @param answers [Hash{Integer => Enrichment, Symbol}] see Asking#answers
      def write(answers)
        now   = current_versions
        asked = answers.keys.select { now[it] == @versions[it] }
        given = answers.slice(*asked).select { |_, answer| answer.is_a?(Enrichment) }
        put_off(rows(asked - given.keys), @work.about.every * 3600, error: nil, attempts: 0)
        keep(given) if given.any?
      end

      # Each is a change of its own, so that whoever forgets a document does not wait for the whole batch.
      # The revision is raised with what each writes, so that this counts also when the batch breaks off.
      # Readers are told every few seconds at most, see Collection#changed!
      def keep(given)
        store = Memory::Store.new(@work.collection)
        given.each { |id, enrichment| store.change { add(id, enrichment) } }
      end

      # What is wrong with one answer is a matter of that one
      def add(id, enrichment)
        document = @documents.find { it.id == id }
        HTM.db.transaction(savepoint: true) { fill(document, *Gift.typed(enrichment, document.kind)) }
      rescue Sequel::NoExistingObject
        nil # it was removed meanwhile
      rescue StandardError => e
        blame(id, e)
      end

      # @param notes [Array<String>] what was left out of what it gave
      def fill(document, enrichment, notes)
        document.lock!
        id  = document.id
        row = rows([ id ]).first
        return if row.nil? || document.forgotten? || current_versions[id] != @versions[id]

        Memory::Annotation.new(document).call do
          row.update(gave: { **row.gave, **Gift.plain(enrichment) }, state: "done", done_at: Time.now, attempts: 0, error: [ unknown(enrichment), *FreeTags.notes(enrichment.terms.to_a), *notes ].compact.join(" ").presence)
          document.fill
        end
      end

      # @return [String, nil] that a vocabulary is not in HTM, so that its terms are no tags
      def unknown(enrichment)
        names = enrichment.terms.to_a.map(&:vocabulary).uniq.select { !FreeTags.vocabulary(it) && HTM::Models::VocabularyTerm.of(it).empty? }.join(", ")
        "The vocabulary #{names} is not in this database. Its terms are kept, but are no tags." unless names.empty?
      end
    end
  end
end
