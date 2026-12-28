# frozen_string_literal: true

module Htmseek
  class Observatory
    # The entities most articles name, each beside the topic that names it most
    module EntityGrid
      ROWS = 26

      # An entity and the articles that name it, by topic: { topic => [ids] }
      Spread = Data.define(:naming, :by_topic) do
        # @param naming [Naming]
        # @return [Spread]
        def self.of(naming) = new(naming:, by_topic: naming.articles.group_by(&:topic).transform_values { |own| own.map(&:id) })

        # @return [Integer] the topic that names it most
        def home = by_topic.max_by { |topic, found| [ found.size, -topic ] }.first

        # In many topics and most often in none of them
        def homeless? = by_topic.size > 4 && naming.size > 10

        # @return [Hash]
        def row = { **naming.row, home:, spread: by_topic.size }

        # @return [Array<Hash>] one for each topic
        def cells = by_topic.map { |topic, articles| { entity: naming.id, topic:, articles: } }

        # @param order [Array<Integer>] ids of the topics; one without a home leads
        # @return [Array] by which the rows are sorted
        def rank(order) = [ homeless? ? -1 : order.index(home), -naming.size, naming.name ]
      end

      module_function

      # @param slice [Slice]
      # @return [Hash] rows: the entities in order; cells: one for each entity and topic
      def of(slice, limit: ROWS)
        order   = slice.topics.map(&:id)
        spreads = slice.namings.max_by(limit, &:rank).map { Spread.of(it) }.sort_by { it.rank(order) }
        { rows: spreads.map(&:row), cells: spreads.flat_map(&:cells) }
      end
    end
  end
end
