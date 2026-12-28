# frozen_string_literal: true

require "forwardable"
require_relative "per_collection"
require_relative "dataset/records"
require_relative "dataset/keeping"
require_relative "dataset/links"
require_relative "dataset/index"

module Htmseek
  # Everything the views show, read once and kept: articles, propositions,
  # entities, tags and topics, linked by id. Nothing here changes the database.
  #
  # An article is a document of the collection, and its id is that of the
  # document. A proposition's is that of its memory. What is about a memory that
  # HTM found goes through #article_of, never by its number to #article. A
  # topic's id is its position.
  class Dataset
    extend Forwardable
    extend Keeping

    # domain: Htmseek::Domain, how the documents are read
    attr_reader :graph, :read_at, :domain

    # entity: one merged into another gives that one; nil when there is none
    def_delegators :@index, :rows, :topics, :entity

    # @param rows [Hash{Symbol => Array<Hash>}] see Graph.rows
    # @param domain [Domain] of the collection
    def initialize(rows, domain: Core::GENERAL)
      @domain  = domain
      @read_at = Time.now
      @once    = Once.new
      @graph   = Graph.build(rows).then { |graph| graph.merge(Clusters.build(graph)) }.freeze
      @index   = Index.build(rows, @graph)
    end

    def articles     = @index.articles.values
    def propositions = @index.propositions.values
    def entities     = @index.entities.values
    def tags         = @index.tags.values

    # What is worked out from it once, and is gone with it
    #
    # @param name [Symbol]
    # @yieldreturn [Object]
    # @return [Object]
    def keep(name, &) = @once.keep(name, &)

    # @return [Article, nil]; the same goes for the others
    def article(id)     = @index.articles[id.to_i]
    def proposition(id) = @index.propositions[id.to_i]
    def tag(id)         = @index.tags[id.to_i]
    def topic(id)       = (id.to_i if id)&.then { it.negative? ? nil : topics[it] }

    # @param node_id [Integer] a memory: a piece of a text, or a proposition
    # @return [Array<Article>] several when they have the same text
    def articles_of(node_id) = @index.articles_of(node_id.to_i)

    # @return [Article, nil] the first of them
    def article_of(node_id) = articles_of(node_id).first

    # @return [Array<String>] the kinds of sources that the articles are from
    def kinds = keep(:kinds) { articles.map(&:kind).uniq }

    # @return [Array<Vocabulary>] those the documents may be filed under
    def vocabularies = Htmseek.registry.vocabularies_for(domain: domain.name, kinds:)

    # @return [Boolean] whether some text is in several memories
    def pieces? = keep(:pieces) { articles.any? { it.node_ids.size > 1 } }
  end
end
