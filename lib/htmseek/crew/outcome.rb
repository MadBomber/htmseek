# frozen_string_literal: true

require_relative "check"

module Htmseek
  module Crew
    # What a statement keeps silent about, and its source says: what came of a study of which it tells only what was done
    # ("Plasma levels were measured in 55 participants"), or the other side of a result ("stronger legs", and arms that
    # were not). The skeptic looks it up, and a program reads what it wrote. See Skeptic::CAME and Skeptic::AGAINST.
    #
    # full: the statement together with it, in one sentence
    Outcome = Data.define(:full) do
      # @param reply [String] what the skeptic wrote
      # @param sources [Hash{Integer, String => String}] id => all of its text
      # @return [Outcome, nil] nil when it wrote no such sentence, says that the statement tells it already, or copied
      #   words for it that no source has
      def self.read(reply, sources)
        found, told, full = %w[found told full].map { |label| Reading.told(reply[/^\W*#{label}\b\W*?[:|][ \t]*(.+)/i, 1]) }
        new(full: bare(full)) if found && full && !told.to_s.match?(/\Ayes\b/i) && Passages.new(sources).home("", Row.copied(found))
      end

      # @return [String] a sentence without the line's last bar and the quotation marks around it
      def self.bare(words) = words.sub(/\s*\|\z/, "").sub(/\A["“](.*)["”]\z/, '\1')

      # @param claims [Array<Claim>]
      # @return [String] them, numbered from 1, as the skeptic reads them
      def self.list(claims) = claims.each_with_index.map { |claim, index| "#{index + 1}. #{claim.plain}" }.join("\n")

      # @param reply [String] a line for each claim, see Skeptic::TOLD
      # @param claims [Array<Claim>] in the order of the list
      # @return [Hash{Integer => Symbol}] number of a claim => :open or :result, for those that can keep something silent
      def self.kinds(reply, claims)
        reply.scan(/^\W*(\d+)\W+(open|result)\b/i).reverse.filter_map { |place, kind| [ claims[place.to_i - 1].number, kind.downcase.to_sym ] if place.to_i.between?(1, claims.size) }.to_h
      end
    end
  end
end
