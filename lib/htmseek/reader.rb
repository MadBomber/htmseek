# frozen_string_literal: true

require_relative "mentions"
require_relative "markdown"
require_relative "tag_path"

module Htmseek
  # What the drawer shows of one thing of a collection: its own facts and what it is
  # connected with. Of the documents only the one that is shown is read; of the others
  # their numbers and a line each. All of it is asked for within the collection.
  #
  # How many documents there are of a name or a term is what a search for it finds:
  # both come from the same ResultSet.
  class Reader
    MOST = 100 # documents, and sentences, that are listed for a name or a term

    LINKED = 100 # documents that are listed as leading to one, and as many that it leads to

    # @param collection [::Collection]
    # @param facts [#memory, #surfaces, #neighbours, #related, #terms] see Facts
    # @param lookup [#documents_saying, #briefs, #tag, #tags_within, #written] see Lookup
    def initialize(collection, facts: Facts, lookup: Lookup)
      @collection = collection
      @facts      = facts
      @lookup     = lookup
    end

    # @param id [Integer] a document's
    # @return [Hash, nil] nil when there is no such document; the same goes for the others
    def article(id)
      data    = only(id)
      article = data.article(id) or return
      names   = names_in(article, data)
      {
        kind: "article", name: article.title, **article.to_h.slice(:id, :url, :venue), people: article.authors,
        facets: Described.new.said(article.kind, article.facets), pieces: article.node_ids.size,
        date: article.date&.iso8601, abstract: Mentions.split(article.abstract, names), format: Markdown.written?(article.kind) ? "markdown" : "plain",
        **links_of(id),
        propositions: article.proposition_ids.map { data.proposition(it) }.map { { id: it.id, text: Mentions.split(it.text, names) } },
        tags: tags_of(article, data), entities: Company.new(data).named_in(article),
        similar: Likeness.new(data, @facts, @lookup).articles(article), memory: @facts.memory(article.node_id)
      }
    end

    # @param id [Integer] the memory's
    def proposition(id)
      document = @lookup.documents_saying([ id ])[id]&.first or return
      data     = only(document)
      proposition = data.proposition(id) or return
      article  = data.article(document)
      text     = proposition.text
      {
        kind: "proposition", id:, name: text, text: Mentions.split(text, names_in(article, data)),
        article: Briefs.article(article), place: position(id, article.proposition_ids),
        entities: proposition.entity_ids.map { Briefs.entity(data.entity(it)) }, similar: Likeness.new(data, @facts, @lookup).propositions(id),
        memory: @facts.memory(id)
      }
    end

    # @param id [Integer] one merged into another entity gives that one
    # @return [Hash, nil] nil also when only forgotten documents name it
    def entity(id)
      entity = HTM::EntityLookup.find(id) or return
      id, name, type = entity.values.values_at(:id, :name, :entity_type)
      found = found_by(kind: :name, key: type, value: name)
      return if found[:total].zero? && @lookup.documents_naming([ id ]).empty?

      said = @lookup.sentences_naming(id)
      {
        kind: "entity", id:, name:, type:, aliases: @lookup.aliases(id) - [ name ], **found,
        propositions: said.first(MOST).map { { id: it[:id], text: it[:text] } },
        sentences: @lookup.count_naming(id), sentences_read: said.size,
        related: @facts.related(id), goes_with: Company.beside(id, HTM::EntityLookup.by_node(said.pluck(:id)))
      }
    end

    # @param id [Integer]
    # @return [Hash, nil] nil also when only forgotten documents have it
    def tag(id)
      tag   = @lookup.tag(id) or return
      name, vocabulary = tag.to_h.values_at(:name, :vocabulary)
      place = Tree.new(@lookup.tags_within(TagPath.levels(name).first), @facts, written: @lookup.method(:written)).place(tag)
      here  = place[:path].last
      return if here[:articles].zero?

      { kind: "tag", id:, name: here[:label], vocabulary:, **place, **found_by(kind: :term, key: "", value: name) }
    end

    private

    # @return [Dataset] in which nothing but this document exists
    def only(document) = Dataset.read(@collection.namespace, documents: [ document ])

    # Names in the article's text come first, as "GH" may be short for two things
    def names_in(article, data)
      surfaces = @facts.surfaces(article.node_ids).map { |name, id| [ name, data.entity(id)&.id ] }
      known    = article.entity_ids.map { data.entity(it) }.flat_map { [ it.name, *it.aliases ].product([ it.id ]) }
      (surfaces + known).select(&:last).uniq(&:first).to_h
    end

    # @param ids [Array<Integer>] of an article's propositions
    # @return [Hash] at: from 1, of:, before: and after: ids
    def position(id, ids)
      index = ids.index(id)
      at    = index + 1
      { at:, of: ids.size, before: (ids[index - 1] if index.positive?), after: ids[at] }
    end

    # What a search by one filter finds
    #
    # @param given [Hash] of Query::Filter
    # @return [Hash] filter: for the address, nil when it cannot say it; total:, articles: the newest first, as many
    #   as are listed, and years: every year of the collection and the documents found in it
    def found_by(**given)
      filter = Query::Filter.new(**given)
      return { filter: nil, total: 0, articles: [], years: [] } unless filter.readable?

      set = ResultSet.new(Query.new.with(filter), @collection)
      { filter: filter.to_s, total: set.total, articles: @lookup.briefs(set.ids.first(MOST)).values, years: years(set.counts.years) }
    end

    # @param counts [ResultSet::Counts::Years]
    # @return [Array<Array(Integer, Integer)>]
    def years(counts)
      now         = counts.now
      first, last = counts.all.keys.minmax
      first ? (first..last).map { [ it, now.fetch(it, 0) ] } : []
    end

    # What a document leads to and what leads to it, among the documents of its collection that are there. The
    # kind of a link is what its source wrote, such as "embed"
    #
    # @param id [Integer] a document's
    # @return [Hash] links_to: and linked_from:, [{ id:, title:, kind: }], the first LINKED of each; link_counts: of all
    def links_of(id, most: LINKED)
      document = ::Document.with_pk(id) or return { links_to: [], linked_from: [], link_counts: { links_to: 0, linked_from: 0 } }
      to, from = document.links_to(limit: most), document.linked_from(limit: most)
      counts   = [ to, from ].any? { it.size >= most } ? document.link_counts : { links_to: to.size, linked_from: from.size }
      { links_to: to.map(&:to_h), linked_from: from.map(&:to_h), link_counts: counts }
    end

    # Each with how many documents are filed there or below it, as a search has it
    def tags_of(article, data)
      tags  = headings_first(article.tag_ids.map { data.tag(it) })
      terms = @facts.terms(tags.select(&:vocabulary).map(&:name))
      filed = @lookup.filed(tags.map(&:name))
      tags.map { |tag| tag.name.then { { **Briefs.tag(tag), name: terms.dig(it, :label) || tag.label, articles: filed.fetch(it, 0) } } }
    end

    # The terms of a vocabulary before the tags that HTM made
    def headings_first(tags) = tags.sort_by { [ it.vocabulary ? 0 : 1, it.name ] }
  end
end

%w[briefs company facts finder forgotten history likeness lookup tree unfound].each { require_relative "reader/#{it}" }
