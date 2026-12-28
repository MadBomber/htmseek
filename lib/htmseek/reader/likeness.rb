# frozen_string_literal: true

module Htmseek
  class Reader
    # What is most like an article or a proposition
    class Likeness
      # An entity in more of the articles than this says little about two that share it
      COMMON = 0.25

      # Added to each rank when two rankings are joined, as HTM does
      RRF = 61

      # @param data [Dataset]
      # @param facts [#neighbours] see Reader::Facts
      def initialize(data, facts)
        @data  = data
        @facts = facts
      end

      # The articles most like one: HTM's own way of joining two rankings
      # (RRF), here of close text and of shared entities, a rare one counting more
      #
      # @param article [Dataset::Article]
      # @return [Array<Hash>] with text: closeness from 0 to 1 and shared: entities, the rarest first
      def articles(article, limit: 6)
        close  = close_articles(article)
        shared = shared_entities(article)
        joined(close.keys, rarest_first(shared)).max_by(limit) { |id, score| [ score, -id ] }
                                                .filter_map { |id, _| brief(id, close[id], shared.fetch(id, [])) }
      end

      # Of the pieces of a text, the closest one counts. An article with a piece
      # in common says the same.
      #
      # @param article [Dataset::Article]
      # @return [Hash{Integer => Float}] closeness of other articles, the closest first
      def close_articles(article)
        nodes = article.node_ids
        close = nodes.to_h { [ it, 1.0 ] }.merge(@facts.neighbours(nodes))
        pairs = close.flat_map { |node, closeness| @data.articles_of(node).map { [ it.id, closeness ] } }
        pairs.reject { |id, _| id == article.id }.reverse.to_h.sort_by { |id, closeness| [ -closeness, id ] }.to_h
      end

      # The propositions with the closest embeddings, from the links HTM keeps
      #
      # @param proposition [Dataset::Proposition]
      # @return [Array<Hash>]
      def propositions(proposition, limit: 8)
        close = close_to(proposition.id).lazy.map { |id, weight| [ @data.proposition(id), weight ] }
        close.select(&:first).first(limit).map do |other, weight|
          { id: other.id, text: other.text, weight: weight.round(3), article: Briefs.article(@data.article(other.article_id)) }
        end
      end

      # @return [Hash{Integer => Array<Integer>}] article => entities it shares with this one, the rarest first
      def shared_entities(article)
        most  = [ @data.articles.size * COMMON, 2 ].max
        found = Hash.new { |hash, key| hash[key] = [] }
        article.entity_ids.sort_by { [ -rarity(it), it ] }.each do |id|
          also = @data.entity(id).article_ids
          (also - [ article.id ]).each { found[it] << id } unless also.size > most
        end
        found
      end

      private

      def brief(id, closeness, shared)
        found = @data.article(id) or return
        { **Briefs.article(found), text: closeness&.round(3), shared: shared.first(4).map { Briefs.entity(@data.entity(it)) } }
      end

      # @param rankings [Array<Array<Integer>>]
      # @return [Hash{Integer => Float}] score of each id
      def joined(*rankings)
        places = rankings.flat_map { it.each_with_index.to_a }
        places.each_with_object(Hash.new(0.0)) { |(id, at), sum| sum[id] += 1.0 / (RRF + at) }
      end

      # @param shared [Hash{Integer => Array<Integer>}] see #shared_entities
      # @return [Array<Integer>] the articles
      def rarest_first(shared) = shared.keys.sort_by { |id| -shared[id].sum { rarity(it) } }

      def rarity(entity_id) = Math.log(@data.articles.size.fdiv(@data.entity(entity_id).article_ids.size))

      # @return [Array<Array(Integer, Float)>] the memories with a link to this one, in either direction, the closest first
      def close_to(id)
        links = @data.rows[:relationships].select { it[:origin] == "embedding_similarity" && it.values_at(:source_id, :target_id).include?(id) }
        links.map { |row| [ row.values_at(:source_id, :target_id).without(id).first || id, row[:weight] ] }
             .sort_by { |other, weight| [ -weight, other ] }.uniq(&:first)
      end
    end
  end
end
