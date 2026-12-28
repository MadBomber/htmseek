# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # The names in the texts, by their types
      class Names
        ASKED = 200 # over all types; HTM counts them without their types

        # A name that is counted. types - Array of its types, the one with the most mentions first. One with
        # two is counted with both, and so its filter has none.
        Name = Data.define(:text, :types, :count) do
          def type = types.first
          def filter = Query::Filter.new(kind: :name, key: types.one? ? type : "", value: text)
        end

        # @param set [ResultSet]
        # @param place [Place]
        # @param listing [Listing]
        def initialize(set, place, listing = Listing.new(set.query, limit: place.settings["column_values"]))
          @set     = set
          @place   = place
          @listing = listing
        end

        # @return [Hash] by: of HTM#facets
        def question = { entities: { limit: ASKED }, entity_type: { limit: ASKED } }

        # @return [Array<Group>] in the order of the domain's kinds. A type whose names are all less frequent is there without any
        def groups
          counts, types = @set.first.values_at(:entities, :entity_type).then { |names, types| [ names, types.keys ] }
          known  = @place.domain.kinds.map(&:type)
          named  = typed(counts)
          groups = (known & types | types).map { group(it, named.fetch(it, [])) }
          groups = groups.map { it.with(more: true) } if counts.size >= ASKED
          groups.reject { it.values.empty? && !it.more }
        end

        # @param type [String]
        # @param listing [Listing]
        # @return [Group, nil]
        def all(type, _path, listing)
          return if type.empty? || !Query::Filter::KEYS[:name].match?(type)

          names = typed(@set.facets(by: { entities: { type:, limit: KEPT } })[:entities]).values.flatten(1)
          self.class.new(@set, @place, listing).group(type, names)
        end

        # @param type [String]
        # @param names [Array<Name>]
        # @return [Group]
        def group(type, names)
          values = names.filter_map { @listing.value(it.filter, it.text, it.count) }
          # A chosen name that is not counted, as one that was asked for by another spelling: every document has it
          spare  = @set.query.filters_of(:name, type).map { @listing.value(it, it.value, @set.total) }
          Group.new(of: "name.#{type}", label: @place.domain.kind(type)&.plural || type.tr("_", " ").capitalize, about: { type: }, **@listing.pick(values, spare))
        end

        private

        # @param counts [Hash{String => Integer}]
        # @return [Hash{String => Array<Name>}] by the type that a name stands with
        def typed(counts)
          types_of(counts.keys).map { |text, types| Name.new(text:, types:, count: counts.fetch(text)) }.sort_by { [ -it.count, it.text ] }.group_by(&:type)
        end

        # @return [Hash{String => Array<String>}] the name => its types, the one with the most mentions first
        def types_of(names)
          return {} if names.empty?

          HTM.db.fetch(<<~SQL, Sequel.pg_array(names, :text), HTM::Namespace.home).to_hash_groups(:name, :entity_type)
            SELECT named.name, entities.entity_type FROM unnest(?) AS named(name) JOIN entities ON lower(entities.name) = lower(named.name)
            WHERE entities.namespace = ? AND entities.deleted_at IS NULL AND entities.merged_into_id IS NULL
            ORDER BY (SELECT count(*) FROM node_entities mention WHERE mention.entity_id = entities.id) DESC, entities.entity_type
          SQL
        end
      end
    end
  end
end
