# frozen_string_literal: true

require_relative "clusters/settling"

module Htmseek
  # Finds topics in the graph that Graph.build made. It calls no model.
  #
  # 1. Two articles are close when they, or their propositions, name the same
  #    entities, have the same tags, or have similar text. An entity or tag that
  #    many articles share counts for little: "Down syndrome" is in most of them.
  # 2. Each article keeps its closest few, and the Louvain method finds the groups
  #    that have more such ties inside than to other groups.
  # 3. A proposition goes with its article. An entity or a tag goes with the
  #    cluster that has most of its articles, or with none when no cluster has.
  # 4. A cluster is named after the entities and tags that set it apart.
  module Clusters
    NEIGHBOURS  = 8   # ties an article keeps
    RESOLUTION  = 2.0 # higher gives more and smaller clusters
    NAME_TERMS  = 3
    SHARED_BY   = 2   # articles of a cluster that must have a term for its name
    COMMON      = 0.2 # a term on more than this share of all articles names no cluster, unless most of them are in it

    module_function

    # @param graph [Hash] see Graph.build
    # @return [Hash] clusters: [{ name:, articles: }], largest first;
    #   membership: cluster position of each point, or -1
    def build(graph, keep: NEIGHBOURS, resolution: RESOLUTION)
      points, layers = graph.values_at(:points, :layers)
      owners   = owners(points, layers[:derived])
      terms    = terms(owners, layers[:mentions] + layers[:tagged])
      articles = articles(points)
      ties     = nearest(ties(terms, similarity(owners, layers[:similar], graph[:weights]), articles.size), keep:)
      groups   = communities(articles, ties, resolution:).sort_by { [ -it.size, it.min ] }

      { clusters: clusters(groups, wordings(terms, points), points), membership: membership(points, owners, terms, groups) }
    end

    # @return [Array<Integer>] positions of the articles
    def articles(points) = points.each_index.select { points[it][:kind] == "article" }

    # @param groups [Array<Array<Integer>>] articles, all of them
    # @return [Array<Hash>] { name:, articles: } of each group
    def clusters(groups, wordings, points)
      count = groups.sum(&:size)
      groups.map { |group| { name: name(group, wordings, count) || points[group.first][:label], articles: group.size } }
    end

    # @return [Array<Integer>] cluster of each point, or -1
    def membership(points, owners, terms, groups)
      cluster = numbered(groups)
      points.each_index.map do |point|
        article = owners[point]
        article ? cluster.fetch(article, -1) : home(terms[point], cluster)
      end
    end

    # @return [Hash{Object => Integer}] the group of each member
    def numbered(groups) = groups.each_with_index.flat_map { |group, position| group.product([ position ]) }.to_h

    # @return [Hash{Integer => Integer}] article of each article and proposition
    def owners(points, derived)
      own = articles(points).to_h { [ it, it ] }
      derived.each_slice(2) { |proposition, article| own[proposition] ||= article if points[article][:kind] == "article" }
      own
    end

    # @param lines [Array<Integer>] memory and term, in turn
    # @return [Hash{Integer => Array<Integer>}] articles of each entity and tag
    def terms(owners, lines)
      lines.each_slice(2).with_object({}) do |(memory, term), found|
        (found[term] ||= []) << owners[memory] if owners.key?(memory)
      end.transform_values(&:uniq)
    end

    # @return [Hash{Array => Float}] for two articles, the weights of the similar
    #   lines between them, less for articles with many of those lines
    def similarity(owners, lines, weights)
      sums   = Hash.new(0.0)
      totals = Hash.new(0.0)
      lines.each_slice(2).zip(weights) do |(from, to), weight|
        pair = owners.values_at(from, to)
        next if pair.include?(nil) || pair.uniq.one?

        sums[pair.minmax] += weight
        pair.each { totals[it] += weight }
      end
      scaled(sums, totals)
    end

    # @param sums [Hash{Array => Float}] of two articles
    # @param totals [Hash{Integer => Float}] of each article
    # @return [Hash{Array => Float}] the sums, less for articles with large totals
    def scaled(sums, totals) = sums.to_h { |pair, sum| [ pair, sum / Math.sqrt(totals.values_at(*pair).reduce(:*)) ] }

    # @param count [Integer] all articles
    # @return [Hash{Array => Float}] how close two articles are: the cosine of
    #   their terms, each weighted by how rare it is, plus their similarity
    def ties(terms, similarity, count)
      dots, squares = products(terms.values, count)
      close = scaled(dots.select { |_pair, dot| dot.positive? }, squares)
      close.merge(similarity) { |_pair, by_terms, by_text| by_terms + by_text }
    end

    # @param holders [Array<Array<Integer>>] articles of each term
    # @return [Array(Hash{Array => Float}, Hash{Integer => Float})] weight of the
    #   terms two articles share, and of all terms of each article
    def products(holders, count)
      dots    = Hash.new(0.0)
      squares = Hash.new(0.0)
      holders.each do |articles|
        rarity = Math.log(count.to_f / articles.size)**2
        articles.each { squares[it] += rarity }
        articles.sort.combination(2) { dots[it] += rarity }
      end
      [ dots, squares ]
    end

    # @return [Hash{Array => Float}] the ties that are among the strongest of
    #   one of their articles
    def nearest(ties, keep: NEIGHBOURS)
      by_article = ties.flat_map { |tie| tie.first.product([ tie ]) }.group_by(&:first)
      by_article.values.flat_map { strongest(it.map(&:last), keep) }.to_h
    end

    # @param ties [Array<Array>] pair and weight
    def strongest(ties, keep) = ties.max_by(keep) { |pair, weight| [ weight, pair ] }

    # The Louvain method: move members to the neighbouring group that raises
    # modularity most, then do the same with the groups as members
    #
    # @param members [Array]
    # @param ties [Hash{Array => Float}] weight of each pair
    # @return [Array<Array>] members of each group
    def communities(members, ties, resolution: RESOLUTION)
      place  = members.each_with_index.to_h
      groups = members.map { [ it ] }
      edges  = ties.map { |pair, weight| [ *place.values_at(*pair), weight ] }
      loop do
        merged, edges = merged(groups, edges, resolution)
        return groups if merged.size == groups.size

        groups = merged
      end
    end

    # One round: members move, and those in one group become one member
    #
    # @return [Array(Array<Array>, Array<Array>)] the groups and the edges between them
    def merged(groups, edges, resolution)
      assigned = consecutive(settle(groups.size, edges, resolution))
      [ groups.zip(assigned).group_by(&:last).values.map { it.flat_map(&:first) }, joined(edges, assigned) ]
    end

    # @return [Array<Integer>] group of each of +size+ members, once no move helps
    def settle(size, edges, resolution) = Settling.new(Settling::Network.of(size, edges), resolution).call

    # @return [Array<Integer>] the labels numbered from 0 in the order they come: [5, 2, 5] is [0, 1, 0]
    def consecutive(labels) = labels.map(&labels.uniq.each_with_index.to_h)

    # @param assigned [Array<Integer>] group of each member
    # @return [Array<Array>] the edges between the groups, and of a group to itself
    def joined(edges, assigned)
      sums = Hash.new(0.0)
      edges.each { |from, to, weight| sums[assigned.values_at(from, to).minmax] += weight }
      sums.map { |pair, weight| [ *pair, weight ] }
    end

    # @param articles [Array<Integer>, nil] articles of an entity or tag
    # @return [Integer] the cluster with more than half of them, or -1
    def home(articles, cluster)
      position, count = articles.to_a.map { cluster[it] }.tally.max_by(&:last)
      count && count * 2 > articles.size ? position : -1
    end

    # Tags such as a:down-syndrome and b:down-syndrome are one wording
    #
    # @return [Hash{String => Array<Integer>}] articles of each wording
    def wordings(terms, points)
      terms.group_by { |term, _articles| plain(points[term][:label]).downcase }
           .to_h { |_key, same| [ plain(points[same.first.first][:label]), same.flat_map(&:last).uniq ] }
    end

    # @param group [Array<Integer>] its articles
    # @param count [Integer] all articles
    # @return [String, nil] the wordings that are more common in the group than
    #   elsewhere, or nil when its articles share none
    def name(group, wordings, count)
      ranked = wordings.filter_map do |wording, articles|
        weight = telling(group, articles, count)
        [ -weight, wording ] if weight
      end
      chosen = distinct(ranked.sort.map(&:last))
      chosen.first(NAME_TERMS).join(", ") unless chosen.empty?
    end

    # @param articles [Array<Integer>] those with a wording
    # @return [Float, nil] how much the wording says about the group; nil when it
    #   cannot name it
    def telling(group, articles, count)
      inside = (articles & group).size
      size   = group.size
      all    = articles.size
      return if inside < [ SHARED_BY, size ].min || (all > COMMON * count && inside * 2 <= all)

      inside * Math.log(count.to_f * inside / (all * size))
    end

    # @return [Array<String>] without those that say the same as one before
    def distinct(wordings)
      wordings.each_with_object([]) { |wording, kept| kept << wording unless kept.any? { alike?(it, wording) } }
    end

    # @return [String] an entity's name, or the last part of a tag, in words
    def plain(label) = label.split(":").last.tr("-", " ")

    # @return [Boolean] whether two terms say the same in a name
    def alike?(one, other)
      one, other = [ one, other ].map { it.downcase.scan(/[[:alnum:]]+/).map { |word| word.delete_suffix("s") } }
      (one & other).any?
    end
  end
end
