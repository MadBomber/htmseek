# frozen_string_literal: true

require_relative "citations"

module Htmseek
  module Crew
    # What an answer that was written before rests on. It decides where the answer may be
    # shown or told again, see Reach#holds?
    #
    # documents, memories - ids of what it cites
    # query - what it was asked of, as in the address; "" for the whole collection
    # bound - whether it speaks of all that it was asked of, and not only of what it cites: a chart
    #         counted all of that, and a question that the planner put in other words may name any of it
    # charts - whether a chart counted any of it. Such a count is right until the collection changes
    # revision - of the collection when it was asked; nil: that was not noted
    Footing = Data.define(:documents, :memories, :query, :bound, :charts, :revision) do
      # @param page [Hash] see Run#page. One from before there was a query was asked of the whole collection
      # @return [Footing] of its answer
      def self.of_page(page)
        answer = page[:answer].to_h
        claims = answer[:blocks].to_a.flat_map { it[:claims] }
        charts = charts?(claims)
        new(documents: answer[:article_ids].to_a, memories: claims.flat_map { it[:cites].to_a }.uniq, query: page[:query].to_s, bound: charts, charts:, revision: page[:revision])
      end

      # What a memory that is made of the page says of itself
      #
      # @param page [Hash]
      # @param claims [Array<Hash>] of its answer, those that go into the memory
      # @return [Hash]
      def self.noted(page, claims)
        charts = charts?(claims)
        { "article_ids" => page[:answer][:article_ids], "memory_ids" => claims.flat_map { it[:cites] }.uniq, "query" => page[:query].to_s, "revision" => page[:revision],
          "bound" => charts || page[:asked] != page[:question], "charts" => charts }
      end

      # @param about [Hash] the metadata of such a memory. One from before all of this was noted was asked of
      #   the whole collection, and may speak of all of it; see also Kept#earlier
      # @return [Footing]
      def self.of_memory(about)
        documents, memories = about.values_at("article_ids", "memory_ids").map(&:to_a)
        new(documents:, memories:, query: about["query"].to_s, bound: about.fetch("bound", true), charts: about.fetch("charts", false), revision: about["revision"])
      end

      # @param claims [Array<Hash>]
      # @return [Boolean] whether one of them cites a chart
      def self.charts?(claims) = claims.any? { it[:charts].to_a.any? }

      # @param now [Integer, nil] the revision of the collection
      # @return [Boolean] whether a chart in it may have counted something else than there is now
      def outdated?(now) = charts && (revision.nil? || revision != now)
    end
  end
end
