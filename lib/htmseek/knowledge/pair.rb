# frozen_string_literal: true

require_relative "rules"

module Htmseek
  module Knowledge
    # Where an entity is named in a proposition, and what type it is.
    # at: character offset
    Mention = Data.define(:entity_id, :type, :surface, :at) do
      # @return [Integer] offset of what follows it
      def past = at + surface.length

      # Is it immediately followed by a cohort noun ("DS patients")?
      def cohort_after?(text) = Pair::COHORT_AFTER.match?(text[past..].to_s)

      # How surely it is the population studied: 2 with a cohort noun just after
      # it ("X patients"), 1 with one just before it ("patients with X"), else 0
      def cohort_rank(text)
        return 2 if cohort_after?(text)

        Rules.cohort?(text[0...at]) ? 1 : 0
      end

      # Does the text name it after "with" and also after "without"?
      def with_and_without?(text)
        name = Regexp.escape(surface.downcase)
        %w[with without].all? { text.match?(/\b#{it}\s+#{name}\b/) }
      end
    end

    # Two mentions of a proposition, first and second in the order of the text,
    # and what the wording around and between them says about the two.
    class Pair < Data.define(:text, :first, :second)
      # The most words that may sit between two mentions for a cue to still read
      # as relating them. Past this they are usually in a list or a long clause,
      # and the togetherness is better left to the untyped relation.
      MAX_GAP_WORDS = 6

      # Between-text that breaks a cohort reading: a comma or "or" (an
      # enumeration of conditions, not one having another), a second "... with"
      # cohort (two separate groups), or a word that sets the two apart rather
      # than relates them.
      NOT_PHENOTYPE = %r{,|/|\bor\b|
                        \b(?:and|or)\s+(?:people|patients|those|individuals|adults|children|women|men)\s+with\b|
                        \b(?:independent\s+of|regardless|rather\s+than|compared\s+(?:with|to)|
                            versus|vs\.?|without|exclud\w+|than|background)\b}x

      # A cohort noun right after a mention: "Down syndrome patients", the
      # adjectival form that names the base condition of the people studied.
      COHORT_AFTER = /\A[\s,]*(?:patients?|children|adults?|individuals?|people|persons?|cases?|
                                 participants?|subjects?)\b/xi

      # @return [Hash{Symbol => Array(Mention, Mention)}] subject and object, by
      #   which of the two is the subject, see Rules::Match
      def roles = { first: [ first, second ], second: [ second, first ] }

      # Can a relation be read here at all?
      def readable? = !(same_family? || comparison? || far_apart?)

      def between  = text[first.past...second.at].to_s

      # Too many words between them for a cue to read as relating them?
      def far_apart? = between.split(/\s+/).count { !it.empty? } > MAX_GAP_WORDS

      # Does what is between them set the two apart, so that neither has the other?
      def set_apart? = NOT_PHENOTYPE.match?(between.downcase)

      # A "patients with X ... patients without X" contrast (a trial's arms or a
      # safety comparison) is not one entity having or treating another. When
      # either mention's exact surface appears after both "with" and "without",
      # the sentence is comparing groups, so the pair is left untyped.
      def comparison?
        low = text.downcase
        [ first, second ].any? { it.with_and_without?(low) }
      end

      # Are the two surfaces the same thing named at two grains, e.g. "myeloid
      # leukemia" inside "myeloid leukemia of Down syndrome"? Such a pair is a
      # naming artifact, not a relation.
      def same_family? = Pair.part?(*[ first, second ].map { it.surface.downcase.strip }.sort_by(&:length))

      # @return [Boolean] whether the shorter name is some of the words of the longer
      def self.part?(short, long)
        short.length >= 4 && long.include?(short) && long.split.size != short.split.size
      end

      # "DiGeorge syndrome and Down syndrome patients": one trailing cohort
      # noun over two diseases joined by "and" — two base conditions studied
      # together, neither a finding of the other.
      def one_cohort? = second.cohort_after?(text) && between.match?(/\A[\s,]*(?:and|or|&|,)\s*\z/i)

      # Which one of two diseases is the population studied, the other being the
      # finding. When both qualify, the one in the adjectival form ("X
      # patients") is the base condition; the one after "with" is the finding.
      #
      # @return [Array(Mention, Mention), nil] the one studied and the other
      def cohort
        return if [ first, second ].any? { it.type != "disease" } || one_cohort? || set_apart?

        case first.cohort_rank(text) <=> second.cohort_rank(text)
        when 1  then roles[:first]
        when -1 then roles[:second]
        end
      end
    end
  end
end
