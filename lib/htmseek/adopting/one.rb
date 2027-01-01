# frozen_string_literal: true

module Htmseek
  class Adopting
    # A document on its way into the tables of the documents
    class One
      # What a document that waits may say of it: these are columns, and no other one is for a plugin to fill
      WAITING = %i[attempts error failed_at].freeze

      attr_reader :document, :memory

      # @param document [Adopting::Document]
      # @param memory [Adopting::Remembered, nil] nil when it is not there
      # @param collection [::Collection]
      # @param kind [String]
      # @param gifts [#call] see Adopting
      def initialize(document, memory, collection:, kind:, gifts:)
        @document   = document
        @memory     = memory
        @collection = collection
        @kind       = kind
        @gifts      = gifts
        @row        = nil
      end

      # @param id [Hash] id: the number it gets; without it, the next one
      # @return [void]
      def store(**id)
        @row    = ::Document.dataset.returning.insert(**row, **id).first
        text    = document.text
        store_gifts
        version = ::Version.dataset.insert(document_id: @row[:id], number: 1, current: !memory.nil?, text:, digest: ::Version.digest(text), fetched_at: document.created_at)
        return unless memory

        ::Piece.dataset.insert(version_id: version, node_id: memory.id, position: 0)
      end

      # @return [Integer, nil] the number of its memory
      def number = memory&.id

      # @return [Array, nil] see Report
      def shared
        mine = @row[:id]
        [ document.key, number, mine ] if number && number != mine
      end

      # @return [String, nil] see Report
      def missing = (document.key if document.memory && memory.nil?)

      # @return [Hash] of the table of documents
      def row
        { collection_id: @collection.id, kind: @kind, key: document.key, title: document.title, address: document.address, date: document.date,
          **filled, **progress, created_at: document.created_at }
      end

      # @return [Hash] with its memory nothing went wrong; without it, it waits for a new one, unless it failed
      def progress = memory ? { attempts: 0, imported_at: document.imported_at } : document.waiting.to_h.slice(*WAITING)

      # @return [Hash] "facets" and "details", as its source brought them
      def own = { "facets" => document.facets, "details" => document.details }

      # @return [Hash{String => Hash}] name of an enricher => what it would have given
      def gifts = @gifts.call(document, memory)

      # @return [Hash{Symbol => Object}] of the columns with what is said beside the text
      def filled
        given = gifts
        all   = given.values.reduce(own) { |sum, gave| Enriching::Gift.add(sum, gave) }
        { **all.transform_keys(&:to_sym), brought: (own if given.any?) }.transform_values { it && Sequel.pg_jsonb(it) }
      end

      private

      # So that nobody is asked for them again
      def store_gifts
        gifts.each { |enricher, gave| ::Enrichment.dataset.insert(document_id: @row[:id], enricher:, state: "done", gave: Sequel.pg_jsonb(gave), done_at: document.imported_at) }
      end
    end
  end
end
