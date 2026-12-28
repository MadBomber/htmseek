# frozen_string_literal: true

require_relative "dataset/records"
require_relative "dataset/keeping"
require_relative "dataset/links"
require_relative "dataset/index"

module Htmseek
  # Everything the views show, read once and kept: articles, propositions,
  # entities, tags and topics, linked by id. Nothing here changes the database.
  #
  # Ids are database ids throughout, except a topic's, which is its position.
  class Dataset
    extend Keeping
    @shelves = PerCollection.new { Shelf.new(it.namespace) }

    attr_reader :graph, :read_at

    # @param rows [Hash{Symbol => Array<Hash>}] see Graph.rows
    def initialize(rows)
      @read_at = Time.now
      @kept    = {}
      @guard   = Monitor.new
      @graph   = Graph.build(rows).then { |graph| graph.merge(Clusters.build(graph)) }.freeze
      @index   = Index.build(rows, @graph)
    end

    def rows         = @index.rows
    def articles     = @index.articles.values
    def propositions = @index.propositions.values
    def entities     = @index.entities.values
    def tags         = @index.tags.values
    def topics       = @index.topics

    # What is worked out from it once, and is gone with it
    #
    # @param name [Symbol]
    # @yieldreturn [Object]
    # @return [Object]
    def keep(name) = @guard.synchronize { @kept[name] ||= yield }

    # @return [Authors] made on first use
    def authors = @authors ||= Authors.new(self)

    # @return [Article, nil]; the same goes for the others
    def article(id)     = @index.articles[id.to_i]
    def proposition(id) = @index.propositions[id.to_i]
    def tag(id)         = @index.tags[id.to_i]
    def topic(id)       = (id.to_i if id)&.then { it.negative? ? nil : topics[it] }

    # @param id [Integer] one merged into another entity gives that one
    # @return [Entity, nil]
    def entity(id) = @index.entity(id)

    # @param node_id [Integer] an article's or a proposition's
    # @return [Article, nil]
    def article_of(node_id) = article(node_id) || proposition(node_id)&.then { article(it.article_id) }
  end
end
