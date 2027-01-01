# frozen_string_literal: true

module Htmseek
  class Adopting
    # A document that was taken over before it was kept apart what its source brought and what was asked for
    # later: what an enricher gives was written among what the source brought, so the next reading would have
    # taken it away. Now it is what the enricher gave.
    #
    # Everything can be done again: what is as it should be is left alone.
    class Mending
      # @param pairs [Hash{::Document => One}]
      # @param apart [#call] see Adopting
      # @return [Hash{String => Integer}] name of an enricher or "stamps" => how many documents were otherwise
      def self.all(pairs, apart:)
        moved   = pairs.flat_map { |document, one| new(document, one.gifts, apart:).call }
        stamped = pairs.count { |document, one| stamp(document, one.document.stamp) }
        { **moved.tally, "stamps" => stamped }.select { |_, count| count.positive? }
      end

      # Without a stamp, the next reading would take the document for changed
      #
      # @return [Boolean] whether it had none
      def self.stamp(document, stamp) = document.listings_dataset.where(stamp: nil).update(stamp:).positive?

      # @param document [::Document]
      # @param gifts [Hash] see One#gifts
      # @param apart [#call] see Adopting
      def initialize(document, gifts, apart:)
        @document = document
        @gifts    = gifts
        @apart    = apart
      end

      # Within a change of the store
      #
      # @return [Array<String>] names of the enrichers whose gifts are apart now
      def call
        @document.lock!
        own, mixed = @apart.call(@document.own)
        missing    = { **mixed, **@gifts }.except(*given) # what the memory says comes first: a reading may have taken it from the document already
        return [] if missing.empty? && mixed.empty?

        Memory::Annotation.new(@document).call do
          missing.each { |enricher, gave| note(enricher, gave) }
          @document.fill(own)
        end
        missing.keys
      end

      private

      # @return [Array<String>] names of the enrichers that gave something
      def given = @document.enrichments_dataset.select_hash(:enricher, :gave).reject { |_, gave| gave.empty? }.keys

      def note(enricher, gave)
        now  = Time.now
        done = { gave: Sequel.pg_jsonb(gave), state: "done", done_at: now, next_at: nil, error: nil }
        ::Enrichment.dataset.insert_conflict(target: %i[document_id enricher], update: { **done, updated_at: now })
                    .insert(document_id: @document.id, enricher:, **done)
      end
    end
  end
end
