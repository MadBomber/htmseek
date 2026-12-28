# frozen_string_literal: true

module Htmseek
  module Overview
    # What a topic lets us ask: the first of the domain's offers (see
    # Htmseek::Offer) that the topic has two things for in the same articles.
    class Question
      TOLD_OF = 2 # articles that must have both subjects of a question

      # @param topic [Htmseek::Dataset::Topic]
      # @param data [Htmseek::Dataset]
      def initialize(topic, data)
        @topic    = topic
        @data     = data
        @articles = topic.article_ids.map { data.article(it) }
      end

      # @return [Hash, nil] text:, topic: (its id), articles: how many speak of it, about:
      def ask = @data.domain.offers.lazy.filter_map { taken(it) }.first

      # @param offer [Offer]
      # @return [Hash, nil] the question, when the topic has something for it
      def taken(offer)
        about, beside, count = offer.of == :topic ? with_topic(offer) : best_pair(firsts(offer), of_kind(offer.beside))
        { text: format(offer.text, about, beside), topic: @topic.id, articles: count, about: Overview.plain(about) } if about
      end

      # @param offer [Offer]
      # @return [Hash{String => Array<Integer>}] articles of the topic, by the name of what is in them; the same goes for the others
      def firsts(offer)
        kind = offer.of
        (kind == :term ? terms : of_kind(kind)).select { |name, _articles| offer.fits?(name) }
      end

      # @param type [String] of entities
      def of_kind(type) = in_topic(entities.select { it.type == type }, &:name)
      def terms         = in_topic(tags.select(&:vocabulary), &:label)

      private

      def entities = @articles.flat_map(&:entity_ids).uniq.map { @data.entity(it) }
      def tags     = @articles.flat_map(&:tag_ids).uniq.map { @data.tag(it) }

      # @yieldreturn [String] the name of one
      def in_topic(things)
        things.to_h { [ yield(it), it.article_ids & @topic.article_ids ] }
      end

      # @return [Array(String, String, Integer), nil] the topic's first other term, and the thing in most articles
      def with_topic(offer)
        name, count = of_kind(offer.beside).transform_values(&:size).max_by(&:last)
        about = other_term(name) if count.to_i >= TOLD_OF
        [ about, name, count ] if about
      end

      # @return [String, nil] the first term of the topic's name that is another
      def other_term(name) = @topic.name.split(", ").find { !Question.same?(it, name) }

      # @return [Array(String, String, Integer), nil] the two that share most articles, and how many
      def best_pair(ones, others)
        pairs = ones.to_a.product(others.to_a).map { |(one, mine), (other, theirs)| [ one, other, (mine & theirs).size ] }
        pairs.reject { |one, other, count| count < TOLD_OF || Question.same?(one, other) }.max_by(&:last)
      end

      # @return [Boolean] whether two names are spellings of one
      def self.same?(one, other) = Overview.plain(one) == Overview.plain(other)
    end
  end
end
