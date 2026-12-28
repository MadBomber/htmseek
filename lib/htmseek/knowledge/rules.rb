# frozen_string_literal: true

module Htmseek
  module Knowledge
    # Reads a predicate from the wording between two entity mentions. No model:
    # a cue phrase and its direction decide the predicate, and HTM::Domain says
    # whether the two types may join by it (checked by the Extractor, not here).
    # The cues are those of a domain, see Htmseek::Relations.
    #
    # A cue is tried in order; the first that is found in the text between the
    # two mentions (and whose direction the Extractor can satisfy) wins.
    # Direction is which mention is the subject: :forward means the earlier one,
    # :reverse the later one. The same cue list serves both orders of a pair, so
    # that "X treats Y" and "treatment of Y with X" both read as treats(X, Y).
    #
    # These methods take plain strings and are tested without a database.
    class Rules
      # One candidate reading of a pair: a predicate, which mention is subject,
      # and whether the sentence denies it.
      Match = Data.define(:predicate, :subject, :negated) # subject: :first | :second

      # @param relations [Htmseek::Relations] of a domain
      def initialize(relations) = @relations = relations

      # @return [Htmseek::Cohort, nil]
      def cohort = @relations.cohort

      # Reads the possible predicates between two mentions, best first.
      #
      # @param between [String] the text from the end of the first mention to
      #   the start of the second, as written
      # @return [Array<Match>] one per cue found, in priority order; empty when
      #   the wording supports nothing
      def read(between)
        low     = between.to_s.downcase
        negated = negated?(low)
        @relations.cues.select { it.pattern.match?(low) }
                  .map { Match.new(predicate: it.predicate.to_sym, subject: it.direction == :forward ? :first : :second, negated:) }
      end

      # Does the wording deny what it says?
      #
      # @param between [String] see #read
      # @return [Boolean]
      def negated?(between) = @relations.denial.match?(between.downcase)

      # Is this a name that is never what acts, such as that of a control group?
      #
      # @param surface [String]
      # @return [Boolean]
      def no_subject?(surface) = @relations.skip_subject&.match?(surface) == true
    end
  end
end
