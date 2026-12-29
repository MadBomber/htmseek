# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # The values of the facets
      class Columns
        SAID = { true => "yes", false => "no" }.freeze
        NONE = "none" # the line of the documents that have no value of a facet
        LACKS = Core::LACKS.key

        # @param set [ResultSet]
        # @param place [Place]
        # @param listing [Listing]
        def initialize(set, place, listing = Listing.new(set.query, limit: place.settings["column_values"]))
          @set     = set
          @place   = place
          @listing = listing
        end

        # @return [Hash] by: of HTM#facets, without those that are counted as if they had no filter; and what the
        #   documents lack, which HTM counts as any other list
        def question = { metadata: [ *(counted - open), LACKS ].to_h { [ it, { limit: @listing.asked } ] } }

        # @return [Array<Group>] those that have a value
        def groups
          answers = @set.first[:metadata].merge(widened)
          lacking = answers.fetch(LACKS, {})
          columns.map { with_none(group(it, answers.fetch(it.name)), lacking.fetch(it.facet.key, 0)) }.reject { it.values.empty? }
        end

        # @param group [Group] of a facet
        # @param count [Integer] documents of the set that have no value of it
        # @return [Group] with the line "none" behind its values, when there are such documents. Of a facet that
        #   no document has a value of there is no such line, unless it is chosen
        def with_none(group, count)
          filter = Query::Filter.new(kind: :facet, key: LACKS, value: group.about[:key])
          on     = @set.query.has?(filter)
          return group unless count.positive? && (on || group.values.any?)

          group.with(values: [ *group.values, Value.new(text: NONE, count:, filter: filter.to_s, on:) ])
        end

        # @param key [String] of any facet that is declared
        # @param listing [Listing]
        # @return [Group, nil]
        def all(key, _path, listing)
          column = @set.asked.column(key) or return
          name   = column.name
          answer = @set.facets(by: { metadata: { name => { limit: KEPT } } }, except: open.include?(name) ? %i[metadata] : [])
          self.class.new(@set, @place, listing).group(column, answer[:metadata].fetch(name))
        end

        # @param column [Matching::Column]
        # @param counts [Hash{Object => Integer}] value => documents, the most first
        # @return [Group]
        def group(column, counts)
          key, label, type = column.facet.to_h.values_at(:key, :label, :type)
          values = counts.filter_map { |value, count| @listing.value(Query::Filter.new(kind: :facet, key:, value: value.to_s), said(column, value), count) }
          Group.new(of: "facet.#{key}", label:, about: { key:, type: type.to_s }, **@listing.pick(values, spare(column)))
        end

        private

        # The chosen values, for those that are not among the counted ones. All documents have them, if the facet narrows.
        def spare(column)
          count = open.include?(column.name) ? 0 : @set.total
          @set.query.filters_of(:facet, column.facet.key).map do |filter|
            text = filter.value
            @listing.value(filter, said(column, column.value(text) || text), count)
          end
        end

        # @return [String] a value for people
        def said(column, value) = (column.source? ? @place.sources : SAID).fetch(value, value).to_s

        # @return [Array<String>] names of the columns that are offered
        def counted = columns.map(&:name)

        # A chosen source is named, also when it is the only one: the trail has its name from here
        def columns = @columns ||= @place.columns(source: @set.query.filters_of(:facet, Core::SOURCE.key).any?)

        # @return [Array<String>] names of the columns with a filter that a second value would widen
        def open = @open ||= @set.asked.open_columns.map(&:name)

        # HTM leaves out every facet's own filter here, also of lists. So it is asked about these only
        #
        # @return [Hash] as metadata: of HTM#facets
        def widened
          names = open & counted
          names.any? ? @set.facets(by: { metadata: names.to_h { [ it, { limit: KEPT } ] } }, except: %i[metadata])[:metadata] : {}
        end
      end
    end
  end
end
