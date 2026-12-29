# frozen_string_literal: true

module Htmseek
  class Reader
    # What is most like an article or a proposition
    class Likeness
      # An entity in more of the articles than this says little about two that share it
      COMMON = 0.25

      # Added to each rank when two rankings are joined, as HTM does
      RRF = 61

      # Of a long text the first pieces tell what it is about
      PIECES = 10

      # @param data [Dataset] with the article in it
      # @param facts [#neighbours] see Facts
      # @param lookup [#size, #documents_with, #documents_saying, #documents_naming, #briefs, #alike, #texts] see Lookup
      def initialize(data, facts, lookup)
        @data   = data
        @facts  = facts
        @lookup = lookup
      end

      # The articles most like one: HTM's own way of joining two rankings
      # (RRF), here of close text and of shared entities, a rare one counting more
      #
      # @param article [Dataset::Article]
      # @return [Array<Hash>] with text: closeness from 0 to 1 and shared: entities, the rarest first
      def articles(article, limit: 6)
        close  = close_articles(article)
        naming = @lookup.documents_naming(article.entity_ids)
        shared = shared_entities(article, naming)
        best   = joined(close.keys, rarest_first(shared, naming)).max_by(limit) { |id, score| [ score, -id ] }.map(&:first)
        @lookup.briefs(best).map { |id, brief| { **brief, text: close[id]&.round(3), shared: shared.fetch(id, []).first(4).map { Briefs.entity(@data.entity(it)) } } }
      end

      # Of the pieces of a text, the closest one counts. An article with a piece
      # in common says the same. When the database fails, as the comparison
      # without the index may by its time, none is close: the article is still
      # read, and what is like it is told by the shared entities alone.
      #
      # @param article [Dataset::Article]
      # @return [Hash{Integer => Float}] closeness of other articles, the closest first
      def close_articles(article)
        closeness(article)
      rescue Sequel::DatabaseError
        Memory::VectorIndex.tell
        {}
      end

      # @param article [Dataset::Article]
      # @return [Hash{Integer => Float}] see #close_articles
      # @raise [Sequel::DatabaseError]
      def closeness(article)
        nodes = article.node_ids
        close = @facts.neighbours(nodes.first(PIECES)).merge(nodes.to_h { [ it, 1.0 ] })
        best  = Hash.new(-1.0)
        @lookup.documents_with(close.keys).each { |node, ids| ids.each { |id| best[id] = [ best[id], close[node] ].max } }
        best.except(article.id).sort_by { |id, closeness| [ -closeness, id ] }.to_h
      end

      # The propositions with the closest embeddings, from the links HTM keeps
      #
      # @param id [Integer]
      # @return [Array<Hash>]
      def propositions(id, limit: 8)
        close  = @lookup.alike(id)
        ids    = close.keys
        owners = @lookup.documents_saying(ids).transform_values(&:first)
        near   = ids.select { owners.key?(it) }.first(limit)
        texts  = @lookup.texts(near)
        briefs = @lookup.briefs(owners.values_at(*near))
        near.map { { id: it, text: texts[it], weight: close[it].round(3), article: briefs[owners[it]] } }
      end

      # @param naming [Hash{Integer => Array<Integer>}] entity => all articles that name it
      # @return [Hash{Integer => Array<Integer>}] article => entities it shares with this one, the rarest first
      def shared_entities(article, naming)
        most  = [ size * COMMON, 2 ].max
        found = Hash.new { |hash, key| hash[key] = [] }
        naming.reject { |_, also| also.size > most }.sort_by { |id, also| [ -rarity(also), id ] }.each do |id, also|
          (also - [ article.id ]).each { found[it] << id }
        end
        found
      end

      private

      def size = @size ||= @lookup.size

      # @param rankings [Array<Array<Integer>>]
      # @return [Hash{Integer => Float}] score of each id
      def joined(*rankings)
        places = rankings.flat_map { it.each_with_index.to_a }
        places.each_with_object(Hash.new(0.0)) { |(id, at), sum| sum[id] += 1.0 / (RRF + at) }
      end

      # @param shared [Hash{Integer => Array<Integer>}] see #shared_entities
      # @return [Array<Integer>] the articles
      def rarest_first(shared, naming) = shared.keys.sort_by { |id| [ -shared[id].sum { rarity(naming.fetch(it)) }, id ] }

      # @param also [Array<Integer>] the articles that name an entity
      def rarity(also) = Math.log(size.fdiv(also.size))
    end
  end
end
