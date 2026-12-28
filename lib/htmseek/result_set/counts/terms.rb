# frozen_string_literal: true

require_relative "tags"
require_relative "rare"

module Htmseek
  class ResultSet
    class Counts
      # The terms of the vocabularies: the first level of each, and what is below the
      # deepest one that is chosen. A term counts with all that is below it.
      class Terms
        # Vocabularies without a prefix of their own are counted together, beside tags that belong to none
        ROOTS = 200

        # Terms at one height of the tree. under - the term above them, nil: the first level;
        # counts - Hash: path => documents
        Level = Data.define(:vocabulary, :under, :counts) do
          def of = under ? "term..#{under}" : "term.#{vocabulary.name}."
          def label = vocabulary&.title || "Terms"
          def about = { vocabulary: vocabulary&.name, under: }
        end

        # @param set [ResultSet]
        # @param place [Place]
        # @param listing [Listing]
        def initialize(set, place, listing = Listing.new(set.query, limit: place.settings["column_values"]))
          @set     = set
          @place   = place
          @listing = listing
        end

        # HTM counts tags in one place of the tree at a time: here, in that of the first vocabulary
        #
        # @return [Hash] by: of HTM#facets
        def question = @place.vocabularies.first(1).to_h { [ :tags, below(it.prefix) ] }

        # @return [Array<Group>] those that have a value
        def groups = named([ *@place.vocabularies.map { roots(it) }, *opened ]).reject { it.values.empty? }

        # @param name [String] of a vocabulary, for its first level
        # @param path [String] or a term, for what is below it
        # @param listing [Listing]
        # @return [Group, nil]
        def all(name, path, listing)
          first  = path.empty?
          return unless first || HTM::InputValidator::TAG_FORMAT.match?(path)

          lister = self.class.new(@set, @place, listing)
          level  = first ? @place.vocabularies.find { it.name == name }&.then { lister.roots(it) } : lister.level(path)
          lister.named([ *level ]).first
        end

        # @param levels [Array<Level>]
        # @return [Array<Group>]
        def named(levels)
          tags = Tags.new([ *levels.flat_map { it.counts.keys }, *chosen ])
          levels.map { group(it, tags) }
        end

        # @param vocabulary [Vocabulary]
        # @return [Level] its first one, without the tags that are none of its terms
        def roots(vocabulary)
          prefix = vocabulary.prefix
          # What was asked first will do, unless this is about more values than the column shows
          counts = below(prefix) == self.class.new(@set, @place).question[:tags] ? @set.first[:tags] : counted(prefix)
          Level.new(vocabulary:, under: nil, counts: prefix ? counts : counts.slice(*(counts.keys & Tags.roots(vocabulary, @place))))
        end

        # @param path [String] of a term
        # @return [Level] what is below it
        def level(path) = Level.new(vocabulary: owner(path), under: path, counts: counted(path))

        private

        def group(level, tags)
          values = level.counts.filter_map { |path, count| value(tags, path, count) }
          Group.new(of: level.of, label: level.label, about: level.about, **@listing.pick(values, level.under ? [] : spare(level, tags)))
        end

        # The chosen terms, which every document has, stand on the first level when they are on none
        def spare(level, tags) = chosen.select { owner(it) == level.vocabulary }.filter_map { value(tags, it, @set.total) }

        def value(tags, path, count)
          @listing.value(Query::Filter.new(kind: :term, key: "", value: path), tags.label(path), count, below: tags.below?(path))
        end

        # @param under [String, nil]
        # @param set [ResultSet]
        # @return [Hash{String => Integer}] path => documents. When a text is looked for in more tags than HTM lists, only tags of
        #   the documents that have one with it: the others are left out by the text anyway
        def counted(under, set = @set)
          counts = set.facets(by: { tags: below(under) })[:tags]
          return counts unless set == @set && under && FreeTags.owner(under) && @listing.short?(counts.keys)

          counted(under, set.narrowed { Rare.new(under, @listing.like).in(it) })
        end

        def below(under) = { under:, depth: 1, limit: under ? @listing.asked : ROOTS }

        # @return [Level, nil] the one below the deepest term that is chosen
        def opened = chosen.max_by { TagPath.depth(it) }&.then { level(it) }

        # @return [Array<String>] paths
        def chosen = @set.query.filters_of(:term).map(&:value)

        # @return [Vocabulary, nil] nil for a tag that is of none
        def owner(path) = @place.vocabularies.find { Tags.of?(it, path, @place) }
      end
    end
  end
end
