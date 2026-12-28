# frozen_string_literal: true

module Atlas
  class Dataset
    # Everything of a dataset by its id; topics in their order.
    # merged: see PubmedGraph.merges
    Index = Data.define(:rows, :merged, :propositions, :articles, :entities, :tags, :topics) do
      # @param rows [Hash{Symbol => Array<Hash>}] see PubmedGraph.rows
      # @param graph [Hash] with its clusters, see PubmedClusters.build
      # @return [Index]
      def self.build(rows, graph)
        memories     = rows[:memories]
        merged       = PubmedGraph.merges(rows[:entities])
        links        = Links.new(rows, merged)
        propositions = Indexing.propositions(memories, links)
        articles     = Indexing.articles(memories, links, Indexing.topic_of_articles(graph), propositions)

        new(rows:, merged:, propositions:, articles:, entities: Indexing.entities(rows, links, merged, propositions),
            tags: Indexing.tags(rows[:tags], links), topics: Indexing.topics(graph[:clusters], articles))
      end

      # @param id [Integer] one merged into another entity gives that one
      # @return [Entity, nil]
      def entity(id) = entities[PubmedGraph.survivor(id.to_i, merged)]
    end

    # Makes the records of an Index out of the rows of the database
    module Indexing
      # What an article may lack
      IDENTIFIERS = { "pmid" => nil, "doi" => nil, "pmcid" => nil, "url" => nil }.freeze

      module_function

      # @return [Hash{Integer => Proposition}] those that belong to an article
      def propositions(memories, links)
        entities = links.entities_of_memories
        memories.reject { Links.article?(it) }.each_with_object({}) do |row, found|
          id         = row[:id]
          article_id = links.owners[id] or next
          found[id]  = Proposition.new(id:, text: row[:content], article_id:, entity_ids: entities.fetch(id, []))
        end
      end

      # @param topics [Hash{Integer => Integer}] see .topic_of_articles
      # @return [Hash{Integer => Article}]
      def articles(memories, links, topics, propositions)
        entities, tags = links.entities_of_articles, links.tags_of_articles
        facts = propositions.values.group_by(&:article_id)
        memories.select { Links.article?(it) }.to_h do |row|
          id = row[:id]
          [ id, Article.new(**text(row), topic: topics.fetch(id, -1), entity_ids: entities.fetch(id, []), tag_ids: tags.fetch(id, []),
                            proposition_ids: facts.fetch(id, []).map(&:id)) ]
        end
      end

      # @return [Hash{Symbol => Object}] the fields of an article that are in its own row
      def text(row)
        meta  = row[:metadata].to_h
        title = meta["title"].to_s
        { id: row[:id], title:, abstract: row[:content].delete_prefix(title).strip, date: row[:occurred_at]&.to_date, journal: meta["journal"],
          authors: Array(meta["authors"]), affiliations: meta["affiliations"].to_h, **identifiers(meta) }
      end

      # @return [Hash{Symbol => String, nil}]
      def identifiers(meta) = IDENTIFIERS.merge(meta.slice(*IDENTIFIERS.keys)).transform_keys(&:to_sym)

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
      def aliases(rows, merged) = Links.grouped(rows.map { [ PubmedGraph.survivor(it[:entity_id], merged), it[:alias] ] })

      # @return [Hash{Integer => Tag}]
      def tags(rows, links)
        nodes = links.memories_of_tags
        rows.to_h do |row|
          id = row[:id]
          [ id, Tag.new(id:, name: row[:name], mesh: !row[:vocabulary_term_id].nil?, article_ids: links.articles_of(nodes.fetch(id, []))) ]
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
