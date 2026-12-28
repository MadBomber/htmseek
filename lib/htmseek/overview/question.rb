# frozen_string_literal: true

module Htmseek
  module Overview
    # What a topic lets us ask. A treatment comes first, else a substance, else
    # the topic's first term, together with the disease that is most often in
    # the same articles.
    class Question
      TOLD_OF      = 2   # articles that must have both subjects of a question
      TREATMENT    = /(?:therapy|training|exercise|rehabilitation|vaccination)\z/i
      NOT_A_REMEDY = /\Aplacebo\z/i

      # @param topic [Htmseek::Dataset::Topic]
      # @param data [Htmseek::Dataset]
      def initialize(topic, data)
        @topic    = topic
        @data     = data
        @articles = topic.article_ids.map { data.article(it) }
      end

      # @return [Hash, nil] text:, topic: (its id), articles: how many speak of it, about:
      def ask = about_a_treatment || about_a_substance || about_a_disease

      def about_a_treatment
        treatment, disease, count = best_pair(treatments, diseases)
        asked(treatment, count, "Does #{treatment} help people with #{disease}?") if count
      end

      def about_a_substance
        substance, disease, count = best_pair(substances, diseases)
        asked(substance, count, "What do the trials report about #{substance} in #{disease}?") if count
      end

      def about_a_disease
        disease, count = diseases.transform_values(&:size).max_by(&:last)
        about = other_term(disease) if count.to_i >= TOLD_OF
        asked(about, count, "What do the articles say about #{about} and #{disease}?") if about
      end

      # @return [Hash{String => Array<Integer>}] articles of the topic, by the name of what is in them; the same goes for the others
      def diseases   = in_topic(entities.select { it.type == "disease" }, &:name)
      def substances = in_topic(entities.select { it.type == "chemical" && !it.name.match?(NOT_A_REMEDY) }, &:name)
      def treatments = in_topic(headings.select { it.label.match?(TREATMENT) }, &:label)

      private

      def entities = @articles.flat_map(&:entity_ids).uniq.map { @data.entity(it) }
      def headings = @articles.flat_map(&:tag_ids).uniq.map { @data.tag(it) }.select(&:mesh)

      # @yieldreturn [String] the name of one
      def in_topic(things)
        things.to_h { [ yield(it), it.article_ids & @topic.article_ids ] }
      end

      # @return [String, nil] the first term of the topic's name that is not +disease+
      def other_term(disease) = @topic.name.split(", ").find { !Question.same?(it, disease) }

      # @return [Array(String, String, Integer), nil] the two that share most articles, and how many
      def best_pair(ones, others)
        pairs = ones.to_a.product(others.to_a).map { |(one, mine), (other, theirs)| [ one, other, (mine & theirs).size ] }
        pairs.reject { |one, other, count| count < TOLD_OF || Question.same?(one, other) }.max_by(&:last)
      end

      def asked(about, count, text) = { text:, topic: @topic.id, articles: count, about: Overview.plain(about) }

      # @return [Boolean] whether two names are spellings of one
      def self.same?(one, other) = Overview.plain(one) == Overview.plain(other)
    end
  end
end
