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
        # counts - Hash: path => documents; cut - whether there are more that are looked for
        Level = Data.define(:vocabulary, :under, :counts, :cut) do
          def initialize(cut: false, **) = super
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
          marked(levels.map { group(it, tags) })
        end

        # @param vocabulary [Vocabulary]
        # @return [Level] its first one, without the tags that are none of its terms
        def roots(vocabulary)
          prefix = vocabulary.prefix
          # What was asked first will do, unless this is about more values than the column shows
          counts = below(prefix) == self.class.new(@set, @place).question[:tags] ? @set.first[:tags] : counted(prefix)
          found  = prefix ? searched(prefix, counts) : { counts: counts.slice(*(counts.keys & Tags.roots(vocabulary, @place))) }
          Level.new(vocabulary:, under: nil, **found)
        end

        # @param path [String] of a term
        # @return [Level] what is below it
        def level(path) = Level.new(vocabulary: owner(path), under: path, **searched(path, counted(path)))

        private

        def group(level, tags)
          values = level.counts.filter_map { |path, count| value(tags, path, count) }
          picked = @listing.pick(values, level.under ? [] : spare(level, tags))
          Group.new(of: level.of, label: level.label, about: level.about, values: picked[:values], more: picked[:more] || level.cut)
        end

        # What is below a term is looked up once the list is cut: of those that are shown only
        #
        # @param groups [Array<Group>]
        # @return [Array<Group>] each value with below:
        def marked(groups)
          deeper = Tags.parents(groups.flat_map(&:values).map { path_of(it) })
          groups.map { |group| group.with(values: group.values.map { told(it, deeper) }) }
        end

        def told(value, deeper) = value.with(below: deeper.include?(path_of(value)))

        # @return [String] of a term that is listed
        def path_of(value) = Query::Filter.read(value.filter).value

        # The chosen terms, which every document has, stand on the first level when they are on none
        def spare(level, tags) = chosen.select { owner(it) == level.vocabulary }.filter_map { value(tags, it, @set.total) }

        def value(tags, path, count)
          @listing.value(Query::Filter.new(kind: :term, key: "", value: path), tags.label(path), count)
        end

        def counted(under) = @set.facets(by: { tags: below(under) })[:tags]

        # @param under [String]
        # @param counts [Hash{String => Integer}] the tags below it, as HTM listed them
        # @return [Hash] counts: with those that are looked for by name and were not listed, and cut: whether there are more of them
        def searched(under, counts)
          known = counts.keys
          return { counts: } unless FreeTags.owner(under) && @listing.short?(Tags.new(known).then { |tags| known.map { tags.label(it) } })

          rare = Rare.new(under, @listing.like, known:).in(@set)
          { counts: counts.merge(rare.counts), cut: rare.cut }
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
