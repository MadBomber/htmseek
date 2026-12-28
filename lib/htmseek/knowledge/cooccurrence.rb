# frozen_string_literal: true

module Htmseek
  module Knowledge
    # The "mentioned together" relation: how much two entities appear in the
    # same articles beyond chance. Normalised pointwise mutual information (nPMI,
    # Bouma 2009) scores each pair in -1..1, so a pair that is always together
    # scores near 1 and a hub like Down syndrome does not out-shout everything
    # just by being common. Only articles count, not propositions, so two
    # entities named in one sentence are not thereby "together" more than once.
    #
    # Pure arithmetic over id-to-article-set maps; tested without a database.
    module Cooccurrence
      # Two entities that are named together. a, b: their ids; articles: shared ids
      Edge = Data.define(:a, :b, :npmi, :articles) do
        def ends = [ a, b ]

        # @return [Hash] as the view draws it
        def row = { a:, b:, npmi:, evidence: articles.size, articles: }
      end

      module_function

      # @param article_ids [Hash{Integer => Array<Integer>}] entity id => its articles
      # @param total [Integer] how many articles there are in all
      # @param min_shared [Integer] fewest shared articles an edge needs
      # @return [Array<Edge>] strongest first; self-pairs and rare pairs dropped
      def edges(article_ids, total, min_shared: 2)
        return [] if total < 2

        sets  = article_ids.transform_values { it.to_a.uniq }
        pairs = pair_counts(invert(sets)).select { |_ends, shared| shared.size >= min_shared }
        found = pairs.filter_map { |ends, shared| edge(ends, shared, sets.values_at(*ends).map(&:size), total) }
        found.sort_by { -it.npmi }
      end

      # @param ends [Array(Integer, Integer)] entity ids
      # @param sizes [Array(Integer, Integer)] in how many articles each is
      # @return [Edge, nil] nil unless they are together more often than by chance
      def edge(ends, shared, sizes, total)
        one, other = ends
        score = npmi(*sizes, shared.size, total)
        Edge.new(a: one, b: other, npmi: score.round(4), articles: shared.sort) if score.positive?
      end

      # @return [Hash{Integer => Array<Integer>}] article id => entities in it
      def invert(sets)
        by_article = Hash.new { |hash, key| hash[key] = [] }
        sets.each { |entity, articles| articles.each { by_article[it] << entity } }
        by_article
      end

      # @return [Hash{Array(Integer,Integer) => Array<Integer>}] ordered id pair => shared articles
      def pair_counts(by_article)
        pairs = by_article.flat_map { |article, entities| entities.uniq.sort.combination(2).to_a.product([ article ]) }
        pairs.group_by(&:first).transform_values { it.map(&:last) }
      end

      # nPMI over articles. p(x)=df(x)/N; p(x,y)=df(x,y)/N.
      #
      # @return [Float] 1 always together, 0 as if independent, <0 avoid
      def npmi(df_a, df_b, df_ab, total)
        return 0.0 if df_a.zero? || df_b.zero? || df_ab.zero?

        p_a  = df_a.to_f / total
        p_b  = df_b.to_f / total
        p_ab = df_ab.to_f / total
        pmi  = Math.log(p_ab / (p_a * p_b))
        pmi / -Math.log(p_ab)
      end
    end
  end
end
