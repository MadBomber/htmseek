# frozen_string_literal: true

require_relative "overview/question"

module Htmseek
  # What the landing view says and draws, worked out from a Dataset.
  #
  # The karyogram borrows two ideas from the laboratory. Chromosomes are lined
  # up at the centromere: here that is a date, the same for every topic, so an
  # arm's length is a number of articles before or after it. And a probe lights
  # up where one thing is: here a subject that both the model found in the text
  # and MeSH has a heading for, so the two can be compared article by article.
  module Overview
    PROBES       = 6
    NEWEST       = 6
    PER_TYPE     = 4
    QUESTIONS    = 6
    NEIGHBOURS   = 2   # lines kept for each article in the small graph

    module_function

    # @param data [Htmseek::Dataset]
    # @return [Hash] see the methods below for the parts
    def build(data)
      articles = data.articles
      split    = split_year(articles.map(&:year))
      {
        split:, probes: probes(data), growing: growing(data, split),
        articles: articles.sort_by { [ it.date.to_s, it.id ] }.map { article(it) },
        topics: data.topics.map { it.to_h.slice(:id, :name) },
        newest: newest(articles).map(&:id), entities: entities(data.entities), questions: questions(data),
        lines: lines(data.graph), counts: counts(data)
      }
    end

    # @return [Hash{Symbol => Integer}] how much there is of everything
    def counts(data) = %i[articles propositions entities tags].to_h { [ it, data.public_send(it).size ] }

    # @param one [Htmseek::Dataset::Article]
    def article(one)
      { id: one.id, title: one.title, date: one.date&.iso8601, journal: one.journal, topic: one.topic, entities: one.entity_ids.size }
    end

    # The year whose first day parts the articles most evenly
    #
    # @param years [Array<Integer, nil>]
    # @return [Integer, nil] nil when they are all of one year
    def split_year(years)
      known = years.compact
      known.uniq.sort.drop(1).min_by { |year| ((known.count { it < year } * 2) - known.size).abs }
    end

    # Subjects that are an entity and a MeSH heading, the most common first
    #
    # @return [Array<Hash>] name:, entity: (its id), found: ids of the articles
    #   that name the entity, mesh: ids of those indexed under the heading
    def probes(data, limit: PROBES)
      # A heading is at several places in the MeSH tree, each a tag of its own
      headings = data.tags.select(&:mesh).group_by { plain(it.label) }
      pairs    = data.entities.filter_map { |entity| probe(entity, headings[plain(entity.name)]) }
      pairs.sort_by { [ -(it[:found] | it[:mesh]).size, it[:name] ] }.first(limit)
    end

    # @param tags [Array<Htmseek::Dataset::Tag>, nil] the places of the heading that has the entity's name
    # @return [Hash, nil]
    def probe(entity, tags)
      { name: entity.name, entity: entity.id, found: entity.article_ids, mesh: tags.flat_map(&:article_ids).uniq } if tags
    end

    # The topic with the largest share of its articles since +split+
    #
    # @param least [Integer] a topic with fewer articles says little about a trend
    # @return [Hash, nil] id:, name:, since:, of:
    def growing(data, split, least: 6)
      return unless split

      recent = data.articles.select { it.year.to_i >= split }.map(&:id)
      trends = data.topics.map { trend(it, recent) }.select { it[:of] >= least }
      trends.max_by { rise(it) }
    end

    # @param recent [Array<Integer>] ids of articles
    # @return [Hash] how many articles of a topic are among the recent
    def trend(topic, recent)
      ids = topic.article_ids
      { id: topic.id, name: topic.name, of: ids.size, since: (ids & recent).size }
    end

    # @return [Array(Float, Integer)] by which trends are compared: the share since the split, then the size
    def rise(trend)
      since, all = trend.values_at(:since, :of)
      [ since.fdiv(all), all ]
    end

    # @return [Array<Htmseek::Dataset::Article>]
    def newest(articles, limit: NEWEST) = articles.select(&:date).max_by(limit) { [ it.date, it.id ] }

    # The entities in the most articles, by type; the type with most entities first
    #
    # @return [Array<Hash>] type:, of: (how many it has), top: [{ id:, name:, articles: }]
    def entities(all, limit: PER_TYPE)
      groups = all.group_by(&:type).map { |type, list| { type:, of: list.size, top: most_named(list, limit) } }
      groups.sort_by { [ -it[:of], it[:type].to_s ] }
    end

    # @return [Array<Hash>] id:, name:, articles: how many name it
    def most_named(entities, limit)
      rows = entities.map { { id: it.id, name: it.name, articles: it.article_ids.size } }
      rows.sort_by { [ -it[:articles], it[:name].downcase ] }.first(limit)
    end

    # One question for each topic that has something to ask about, the best
    # supported first
    #
    # @return [Array<Hash>] text:, topic: (its id), articles: how many speak of it
    def questions(data, limit: QUESTIONS)
      asked = data.topics.filter_map { question(it, data) }
      asked.uniq { it[:about] }.max_by(limit) { it[:articles] }.map { it.except(:about) }
    end

    # @return [Hash, nil] see Question
    def question(topic, data) = Question.new(topic, data).ask

    # For the small graph: the closest texts of each article
    #
    # @param graph [Hash] see Graph.build; its similar lines are in descending order of weight
    # @return [Array<Array(Integer, Integer)>] ids of two articles
    def lines(graph, each: NEIGHBOURS)
      drawn = Hash.new(0)
      article_pairs(graph).select { draw?(it, drawn, each) }
    end

    # @return [Array<Array(Integer, Integer)>] ids of the articles at the ends of each similar line
    def article_pairs(graph)
      points = graph[:points].map { it[:id] if it[:kind].to_s == "article" }
      graph[:layers][:similar].each_slice(2).map { points.values_at(*it) }.select(&:all?)
    end

    # Counts the line at both articles, unless each of them has enough
    #
    # @param drawn [Hash{Integer => Integer}] lines of each article so far
    def draw?(ids, drawn, most)
      return false if drawn.values_at(*ids).min >= most

      ids.each { drawn[it] += 1 }
      true
    end

    # @return [String] a name without what two spellings of it differ in
    def plain(name) = name.downcase.gsub(/[^[:alnum:]]+/, " ").strip
  end
end
