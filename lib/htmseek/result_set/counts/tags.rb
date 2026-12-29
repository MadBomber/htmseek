# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # What the tags are called, which of them have others below, and which
      # vocabulary they are of
      class Tags
        # @param vocabulary [Vocabulary]
        # @param place [Place]
        # @return [Array<String>] the first levels of its terms' paths
        def self.roots(vocabulary, place)
          name = vocabulary.name
          Asking.new(place).keep([ :roots, name ]) do
            HTM.db[:vocabulary_terms].where(vocabulary: name).distinct.select_map(Sequel.function(:split_part, :path, ":", 1).as(:root))
          end
        end

        # @param path [String] of a tag
        # @return [Boolean] whether it is of the vocabulary
        def self.of?(vocabulary, path, place)
          prefix = vocabulary.prefix
          prefix ? TagPath.within?(path, prefix) : roots(vocabulary, place).include?(TagPath.levels(path).first)
        end

        # @param paths [Array<String>] of tags; each takes a look through all of them, so only those that are shown
        # @return [Array<String>] those that a tag of this collection is below
        def self.parents(paths)
          return [] if paths.empty?

          HTM.db.fetch(<<~SQL, Sequel.pg_array(paths, :text), HTM::Namespace.home).select_map(:path)
            SELECT path FROM unnest(?) AS path
            WHERE EXISTS (SELECT 1 FROM tags WHERE namespace = ? AND deleted_at IS NULL AND starts_with(tags.name, path || ':'))
          SQL
        end

        # @param paths [Array<String>]
        def initialize(paths) = @paths = paths

        # @return [String] as its vocabulary has it, or as it is written in the documents, or the last level in words
        def label(path) = labels.fetch(path) { TagPath.label(path) }

        private

        def labels = @labels ||= @paths.empty? ? {} : HTM.db[:vocabulary_terms].where(path: @paths).select_hash(:path, :label).merge(FreeTags::Names.last(@paths))
      end
    end
  end
end
