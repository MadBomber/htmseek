# frozen_string_literal: true

module Htmseek
  class Reader
    # The documents of a collection that were taken out of its memory, and can be restored
    class Forgotten
      MOST    = 50 # that a page has
      COLUMNS = %i[id title date forgotten_at forgotten_by].freeze

      # @param collection [::Collection]
      # @param limit [Integer]
      # @param page [Integer] from 1
      def initialize(collection, limit: MOST, page: 1)
        @collection = collection
        @limit      = limit
        @page       = page
      end

      # @return [Hash] count: of all, pages:, documents: of this page, the last forgotten first
      def to_h
        count = documents.count
        { count:, page: @page, pages: count.ceildiv(@limit), documents: shown.map { brief(it) } }
      end

      private

      def shown = documents.reverse(:forgotten_at, :id).limit(@limit, (@page - 1) * @limit).select(*COLUMNS).naked.all

      def documents = ::Document.where(collection_id: @collection.id).exclude(forgotten_at: nil)

      # by: an email, or the name of the source that no longer had it
      #
      # @param document [Hash] COLUMNS
      def brief(document)
        id, title, date, at, by = document.values_at(*COLUMNS)
        { id:, title:, date: date&.iso8601, forgotten_at: at.iso8601, by: names.fetch(by, by) }
      end

      # @return [Hash{String => String}] as in forgotten_by => name
      def names = @names ||= @collection.sources.to_h { [ "source:#{it.id}", it.name ] }
    end
  end
end
