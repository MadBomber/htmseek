# frozen_string_literal: true

module Htmseek
  class Dataset
    # Everything of a dataset by its id; topics in their order.
    # merged: see Graph.merges, owners: see Links
    Index = Data.define(:rows, :merged, :owners, :propositions, :articles, :entities, :tags, :topics) do
      # @param rows [Hash{Symbol => Array<Hash>}] see Graph.rows
      # @param graph [Hash] with its clusters, see Clusters.build
      # @return [Index]
      def self.build(rows, graph)
        memories     = rows[:memories]
        merged       = Graph.merges(rows[:entities])
        links        = Links.new(rows, merged)
        propositions = Indexing.propositions(memories, links)
        articles     = Indexing.articles(rows, links, Indexing.topic_of_articles(graph), propositions)

        new(rows:, merged:, owners: links.owners, propositions:, articles:, entities: Indexing.entities(rows, links, merged, propositions),
            tags: Indexing.tags(rows[:tags], links), topics: Indexing.topics(graph[:clusters], articles))
      end

      # @param id [Integer] one merged into another entity gives that one
      # @return [Entity, nil]
      def entity(id) = entities[Graph.survivor(id.to_i, merged)]

      # @param node_id [Integer]
      # @return [Array<Article>]
      def articles_of(node_id) = articles.values_at(*owners.fetch(node_id, [])).compact
    end

    # Makes the records of an Index out of the rows of the database
    module Indexing
      module_function

      # @return [Hash{Integer => Proposition}] those that belong to an article
      def propositions(memories, links)
        entities = links.entities_of_memories
        memories.each_with_object({}) do |row, found|
          id         = row[:id]
          article_id = links.owners_of(id).first or next
          found[id]  = Proposition.new(id:, text: row[:content], article_id:, entity_ids: entities.fetch(id, []))
        end
      end

      # @param topics [Hash{Integer => Integer}] see .topic_of_articles
      # @return [Hash{Integer => Article}]
      def articles(rows, links, topics, propositions)
        entities, tags = links.entities_of_articles, links.tags_of_articles
        facts, nodes   = links.facts_of_articles(propositions.keys), nodes_of_articles(rows[:pieces])
        described      = Described.new
        Described.rows(rows).to_h do |id, row|
          [ id, Article.new(id:, **text(row, described), node_ids: nodes.fetch(id, []), topic: topics.fetch(id, -1), entity_ids: entities.fetch(id, []),
                            tag_ids: tags.fetch(id, []), proposition_ids: facts.fetch(id, [])) ]
        end
      end

      # @param row [Described::Row]
      # @return [Hash{Symbol => Object}] the fields of an article that are in its own row
      def text(row, described)
        kind, key, title, date, url = row.to_h.values_at(:kind, :key, :title, :date, :address)
        facets = described.facets(row)
        { kind:, key:, title:, date:, url:, abstract: row.body, facets:, venue: described.venue(kind, facets), people: row.people }
      end

      # @param pieces [Array<Hash>] in the order of the text
      # @return [Hash{Integer => Array<Integer>}] memories of each article's text
      def nodes_of_articles(pieces) = Links.grouped(pieces.map { it.values_at(:document_id, :node_id) })

      # @return [Hash{Integer => Entity}] without those that were merged into another
      def entities(rows, links, merged, propositions)
        nodes   = links.memories_of_entities
        aliases = aliases(rows[:aliases], merged)
        rows[:entities].reject { it[:merged_into_id] }.to_h do |row|
          id    = row[:id]
          found = nodes.fetch(id, [])
          [ id, Entity.new(id:, name: row[:name], type: row[:entity_type], aliases: aliases.fetch(id, []),
                           article_ids: links.articles_of(found), proposition_ids: found.select { propositions.key?(it) }) ]
        end
      end

      # @return [Hash{Integer => Array<String>}] other names of each entity
      def aliases(rows, merged) = Links.grouped(rows.map { [ Graph.survivor(it[:entity_id], merged), it[:alias] ] })

      # @return [Hash{Integer => Tag}]
      def tags(tags, links)
        nodes = links.memories_of_tags
        tags.to_h do |row|
          id = row[:id]
          [ id, Tag.new(id:, name: row[:name], vocabulary: row[:vocabulary], article_ids: links.articles_of(nodes.fetch(id, []))) ]
        end
      end

      # @return [Array<Topic>]
      def topics(clusters, articles)
        by_topic = articles.values.group_by(&:topic)
        clusters.each_with_index.map { |cluster, id| Topic.new(id:, name: cluster[:name], article_ids: by_topic.fetch(id, []).map(&:id)) }
      end

      # @return [Hash{Integer => Integer}] position of each article's cluster, or -1
      def topic_of_articles(graph)
        points = graph[:points].zip(graph[:membership])
        points.select { |point, _topic| point[:kind] == "article" }.to_h { |point, topic| [ point[:id], topic ] }
      end
    end
  end
end
