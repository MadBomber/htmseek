# frozen_string_literal: true

require "json"
require_relative "clusters"
require_relative "graph/rows"
require_relative "origin"

module Htmseek
  # Turns the rows of an HTM database into a graph, and the graph into a page
  module Graph
    TEMPLATE    = File.join(__dir__, "graph/template.html")
    PLACEHOLDER = "__GRAPH_DATA__"

    # Layer of a node_relationships row, by its origin
    RELATIONSHIP_LAYERS = { "embedding_similarity" => :similar, "entity_cooccurrence" => :shared }.freeze

    ARTICLE_FIELDS = %w[url doi pmid pmcid journal authors].freeze

    module_function

    # @return [Hash{Symbol => Array<Hash>}] see Rows.read
    def rows(...) = Rows.read(...)

    # @param rows [Hash{Symbol => Array<Hash>}] see .rows
    # @return [Hash] points: an array of hashes; layers: name => flat array of
    #   point positions, two for each line; weights: of the similar layer's
    #   lines, which are in descending order of weight
    def build(rows)
      points  = points(rows)
      index   = points.each_with_index.to_h { |point, position| [ point[:key], position ] }
      similar = related(rows, :similar, index)

      {
        points: points.map { { id: it[:key].last, **it.except(:key) } },
        layers: layers(rows, index, similar),
        weights: similar.map { |_pair, weight| weight.floor(3) } # floor: 0.8996 is not "at least 0.9"
      }
    end

    # @param index [Hash] point key => position
    # @param similar [Array<Array>] see .strongest
    # @return [Hash{Symbol => Array<Integer>}] positions, two a line
    def layers(rows, index, similar)
      {
        derived: lines(keys(rows[:links], %i[memory from_node_id], %i[memory to_node_id]), index),
        mentions: lines(keys(mentions(rows), %i[memory node_id], %i[entity entity_id]), index),
        tagged: lines(keys(rows[:taggings], %i[memory node_id], %i[tag tag_id]), index),
        shared: related(rows, :shared, index).flat_map(&:first),
        similar: similar.flat_map(&:first),
        robot: lines(keys(rows[:robot_nodes], %i[robot robot_id], %i[memory node_id]), index)
      }
    end

    # @param ends [Array<Array(Symbol, Symbol)>] kind of point and the column with its id
    # @return [Array<Array>] the point keys each row joins
    def keys(rows, *ends) = rows.map { ends_of(it, ends) }
    def ends_of(row, ends) = ends.map { |kind, column| [ kind, row[column] ] }

    # @return [Array<Hash>] the mentions, of the entities as they are now
    def mentions(rows)
      merged = merges(rows[:entities])
      rows[:mentions].map { it.merge(entity_id: survivor(it[:entity_id], merged)) }
    end

    # @param layer [Symbol] one of RELATIONSHIP_LAYERS
    # @return [Array<Array>] see .strongest
    def related(rows, layer, index)
      strongest(rows[:relationships].select { RELATIONSHIP_LAYERS[it[:origin]] == layer }, index)
    end

    # The page draws points in this order, so articles are on top of propositions
    #
    # @return [Array<Hash>] key:, kind:, label: and what the kind has besides
    def points(rows)
      articles, others = rows[:memories].partition { Origin.pubmed?(it) }

      [
        *others.map { proposition_point(it) }, *rows[:tags].map { tag_point(it) }, *entity_points(rows),
        *articles.map { article_point(it) }, *rows[:robots].map { robot_point(it) }
      ]
    end

    # One for each entity that was not merged into another
    def entity_points(rows)
      aliases = rows[:aliases].group_by { it[:entity_id] }
      rows[:entities].reject { it[:merged_into_id] }.map { entity_point(it, aliases.fetch(it[:id], [])) }
    end

    def proposition_point(row) = { key: [ :memory, row[:id] ], kind: "proposition", label: row[:content] }
    def robot_point(row)       = { key: [ :robot, row[:id] ], kind: "robot", label: row[:name].to_s }
    def tag_point(row)         = { key: [ :tag, row[:id] ], kind: "tag", label: row[:name], mesh: !row[:vocabulary_term_id].nil? }

    def article_point(row)
      content  = row[:content]
      metadata = row[:metadata].to_h
      title    = metadata["title"]
      {
        key: [ :memory, row[:id] ], kind: "article",
        label: title || content.lines.first.to_s.strip, text: content.sub(title.to_s, "").strip,
        date: row[:occurred_at]&.strftime("%Y-%m-%d"),
        **metadata.slice(*ARTICLE_FIELDS).transform_keys(&:to_sym)
      }
    end

    def entity_point(row, aliases)
      { key: [ :entity, row[:id] ], kind: "entity", label: row[:name], type: row[:entity_type], aliases: aliases.map { it[:alias] } }
    end

    # @return [Hash{Integer => Integer}] merged entity's id => the id it went into
    def merges(entities)
      entities.map { it.values_at(:id, :merged_into_id) }.select(&:last).to_h
    end

    # @return [Integer] the entity that +id+ is part of now
    def survivor(id, merged)
      seen = []
      while merged.key?(id) && !seen.include?(id)
        seen << id
        id = merged[id]
      end
      id
    end

    # @param pairs [Array<Array>] two point keys each
    # @param index [Hash] point key => position
    # @return [Array<Integer>] positions, two a line, without repeated lines and
    #   lines to a point that is not there
    def lines(pairs, index)
      pairs.map { |pair| index.values_at(*pair) }.select(&:all?).uniq.flatten
    end

    # A relationship is stored once in each direction; it is one line here
    #
    # @param relationships [Array<Hash>]
    # @return [Array<Array>] [[position, position], weight], strongest first
    def strongest(relationships, index)
      relationships.group_by { it.values_at(:source_id, :target_id).minmax }
                   .map { |ids, group| [ index.values_at(*[ :memory ].product(ids)), group.map { it[:weight] }.max ] }
                   .select { |pair, _weight| pair.all? }
                   .sort_by { |pair, weight| [ -weight, pair ] }
    end

    # @param graph [Hash] see .build
    # @param template [String] a page with PLACEHOLDER in a JSON script element
    # @return [String] the page. No "<" of the data is left as such, so that a
    #   title cannot end the script element.
    def page(graph, template)
      json = JSON.generate(graph).gsub("<", '\u003c')
      template.sub(PLACEHOLDER) { json }
    end
  end
end
