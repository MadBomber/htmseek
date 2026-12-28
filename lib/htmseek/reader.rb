# frozen_string_literal: true

require_relative "mentions"
require_relative "tag_path"

module Htmseek
  # What the drawer shows of one thing: its own facts and what it is connected
  # with. Links come from the Dataset, what HTM knows about a memory from Facts.
  class Reader
    # @param data [Dataset]
    # @param facts [#memory, #surfaces, #neighbours, #related, #terms]
    def initialize(data, facts: Facts)
      @data     = data
      @facts    = facts
      @likeness = Likeness.new(data, facts)
      @tree     = Tree.new(data, facts)
    end

    # @return [Hash, nil] nil when there is no such article; the same goes for the others
    def article(id)
      article = @data.article(id) or return
      names = names_in(article)
      {
        kind: "article", name: article.title, **article.to_h.slice(:id, :url, :venue), people: article.authors,
        facets: Described.new.said(article.kind, article.facets), pieces: article.node_ids.size,
        date: article.date&.iso8601, abstract: Mentions.split(article.abstract, names),
        propositions: article.proposition_ids.filter_map { @data.proposition(it) }.map { { id: it.id, text: Mentions.split(it.text, names) } },
        tags: tags_of(article), entities: Company.new(@data).named_in(article), topic: @data.topic(article.topic)&.then { Briefs.topic(it) },
        similar: @likeness.articles(article), memory: @facts.memory(article.node_id)
      }
    end

    def proposition(id)
      proposition = @data.proposition(id) or return
      article  = @data.article(proposition.article_id)
      id, text = proposition.to_h.values_at(:id, :text)
      {
        kind: "proposition", id:, name: text, text: Mentions.split(text, names_in(article)),
        article: Briefs.article(article), place: position(id, article.proposition_ids),
        entities: proposition.entity_ids.map { Briefs.entity(@data.entity(it)) }, similar: @likeness.propositions(proposition),
        memory: @facts.memory(id)
      }
    end

    def entity(id)
      entity = @data.entity(id) or return
      {
        kind: "entity", **Briefs.entity(entity), aliases: entity.aliases - [ entity.name ], **found_in(entity),
        propositions: entity.proposition_ids.map { @data.proposition(it) }.map { { id: it.id, text: it.text, article_id: it.article_id } },
        related: @facts.related(entity.id), goes_with: Company.new(@data).goes_with(entity)
      }
    end

    def tag(id)
      tag = @data.tag(id) or return
      place = @tree.place(tag)
      { kind: "tag", id: tag.id, name: place[:path].last[:label], vocabulary: tag.vocabulary, **place, **found_in(tag) }
    end

    def topic(id)
      topic = @data.topic(id) or return
      inside   = topic.article_ids.map { @data.article(it) }
      contrast = Contrast.new(@data.articles)
      {
        kind: "topic", id: topic.id, name: topic.name, **found_in(topic),
        entities: contrast.distinctive(inside, :entity_ids).map { |entity, shares| { **Briefs.entity(@data.entity(entity)), **shares } },
        tags: contrast.distinctive(inside, :tag_ids).map { |tag, shares| { **Briefs.tag(@data.tag(tag)), **shares } }
      }
    end

    private

    # Names in the article's text come first, as "GH" may be short for two things
    def names_in(article)
      surfaces = @facts.surfaces(article.node_ids).map { |name, id| [ name, @data.entity(id)&.id ] }
      known    = article.entity_ids.map { @data.entity(it) }.flat_map { [ it.name, *it.aliases ].product([ it.id ]) }
      (surfaces + known).select(&:last).uniq(&:first).to_h
    end

    # @param ids [Array<Integer>] of an article's propositions
    # @return [Hash] at: from 1, of:, before: and after: ids
    def position(id, ids)
      index = ids.index(id)
      at    = index + 1
      { at:, of: ids.size, before: (ids[index - 1] if index.positive?), after: ids[at] }
    end

    # @param thing [#article_ids]
    # @return [Hash] articles: the newest first, years: every year the memory covers and the articles in it
    def found_in(thing)
      ids = thing.article_ids
      { articles: articles(ids), years: years(ids) }
    end

    def articles(ids) = ids.map { @data.article(it) }.sort_by { [ it.date.to_s, it.id ] }.reverse.map { Briefs.article(it) }

    # @return [Array<Array(Integer, Integer)>]
    def years(ids)
      counts = ids.filter_map { @data.article(it).year }.tally
      first, last = @data.articles.filter_map(&:year).minmax
      first ? (first..last).map { [ it, counts.fetch(it, 0) ] } : []
    end

    def tags_of(article)
      tags  = headings_first(article.tag_ids.map { @data.tag(it) })
      terms = @facts.terms(tags.select(&:vocabulary).map(&:name))
      tags.map { { **Briefs.tag(it), name: terms.dig(it.name, :label) || it.label, articles: it.article_ids.size } }
    end

    # The terms of a vocabulary before the tags that HTM made
    def headings_first(tags) = tags.sort_by { [ it.vocabulary ? 0 : 1, it.name ] }
  end
end

%w[briefs company contrast facts forgotten history likeness tree].each { require_relative "reader/#{it}" }
