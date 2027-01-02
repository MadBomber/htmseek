# frozen_string_literal: true

require "securerandom"
require_relative "kept"
require_relative "text"
require_relative "words"
require_relative "../material"

module Htmseek
  module Crew
    # What a run starts from, and does not change
    #
    # reach: what may be read, and library: where it is looked up;
    # crew: what the network of robots is called in RunLog;
    # parent: the page the question follows up on, or nil; finished: gets the page at the end;
    # at: the time of day it began; started: the same on the clock that is never set;
    # words: of the collection's domain
    Brief = Data.define(:id, :crew, :question, :reach, :library, :model, :parent, :finished, :at, :started, :words) do
      def self.clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      def initialize(**given)
        now = Time.now
        super(id: "#{now.strftime('%Y%m%d-%H%M%S')}-#{SecureRandom.hex(3)}", at: now, started: self.class.clock, crew: "crew", parent: nil, finished: ->(_page) { },
              words: Words.of(given[:reach].data), **given)
      end

      # For error messages: not all that it holds
      def inspect = "#<#{self.class} #{id}>"

      # @return [Dataset] the documents that may be read
      def data = reach.data

      # @return [Float] seconds since it began
      def elapsed = (self.class.clock - started).round(1)

      # @return [Hash, nil] what a page says of the one before it
      def parent_link = parent&.slice(:id, :question)

      # A topic is called after names and tags, or after the title of a document when its documents share none:
      # that is a document's text, so it stands between the marks.
      #
      # @return [Hash] what the planner has to know about the memory
      def about
        articles = data.articles
        { count: articles.size, years: articles.filter_map(&:year).minmax.uniq.join(" to "), topics: Material.mark(data.topics.map { it.name.split(", ").first }.join(", ")) }
      end

      # @return [String] the question before this one, as it was understood
      def asked_before = parent[:asked] || parent[:question]

      # @return [String, nil] the question before this one, and what the answer was
      def earlier
        return unless parent
        answer = parent[:answer] or return "Earlier question: #{asked_before}"
        said   = Kept.sound(answer).map { it[:text].gsub(Answer::CITATION, "") }.join(" ")
        "Earlier question: #{asked_before}\nIts answer: #{Text.shorten(said, 700)}"
      end

      # What the planner wants, made fit for use
      #
      # @param question [String, nil] complete in itself; counts only for a question that follows up on another
      # @param searches [Array<String>]
      # @param names [Array<String>]
      # @param chart [Boolean] whether the planner wants one. A question for a number of documents gets one in any case:
      #   the planner says no to some of them, and then nothing that the writer reads has the number (issue 163)
      # @return [Hash] question:, searches:, names:, chart:
      def plan(chart:, question: nil, searches: [], names: [])
        asked    = understood(question.to_s.strip)
        searches = tidy(searches, 4)
        if left_as_it_was?(asked)
          asked    = "#{self.question.sub(/[?.!\s]*\z/, '')}? (After: #{asked_before})"
          searches = searches.map { |search| "#{search} #{names.first(2).join(' ')}".strip }
        end
        { question: asked, searches: searches.empty? ? [ asked ] : searches, names: tidy(names, 3), chart: chart || words.count_wanted?(asked) }
      end

      private

      def understood(asked) = parent && !asked.empty? ? asked : question

      # A follow-up that the planner did not touch: "which of these" finds anything
      # at all, so the earlier question goes with it
      def left_as_it_was?(asked) = parent && Text.plain(asked) == Text.plain(question)

      # @return [Array<String>] at most +most+ of them, none twice or blank
      def tidy(words, most) = words.map { it.to_s.strip }.reject(&:empty?).uniq(&:downcase).first(most)
    end
  end
end
