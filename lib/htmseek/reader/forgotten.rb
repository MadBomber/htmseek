# frozen_string_literal: true

module Htmseek
  class Reader
    # The documents of a collection that were taken out of its memory, and can be restored
    class Forgotten
      MOST = 500 # that a list has

      # @param collection [::Collection]
      def initialize(collection)
        @collection = collection
      end

      # @return [Hash] count: of all, documents: the last forgotten first
      def to_h = { count: documents.count, documents: documents.reverse(:forgotten_at, :id).limit(MOST).map { brief(it) } }

      private

      def documents = ::Document.where(collection_id: @collection.id).exclude(forgotten_at: nil)

      # by: an email, or the name of the source that no longer had it
      def brief(document)
        id, title, date, at, by = document.values.values_at(:id, :title, :date, :forgotten_at, :forgotten_by)
        { id:, title:, date: date&.iso8601, forgotten_at: at.iso8601, by: names.fetch(by, by) }
      end

      # @return [Hash{String => String}] as in forgotten_by => name
      def names = @names ||= @collection.sources.to_h { [ "source:#{it.id}", it.name ] }
    end
  end
end
