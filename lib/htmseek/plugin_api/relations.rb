# frozen_string_literal: true

module Htmseek
  # One wording that says how two names are related
  #
  # predicate - as the profile calls it: "treats"
  # pattern   - Regexp, tried on the lower-cased text between the two names
  # direction - :forward when the first of the two names is the subject ("X treats Y"),
  #             :reverse when it is the second ("Y treated with X")
  class Cue < Value.define(:predicate, :pattern, direction: :forward)
    DIRECTIONS = %i[forward reverse].freeze

    # @return [Array<String>] what is not possible, in words
    def problems
      name = predicate.to_s
      [ *("has no predicate" if name.empty?),
        *("has a pattern that is no Regexp" unless pattern.is_a?(Regexp)),
        *("must be forward or reverse" unless DIRECTIONS.include?(direction)) ].map { "the cue #{name.inspect} #{it}" }
    end
  end

  # Two names of one kind, of which one is what was studied and the other what
  # was found in it: "adults with Down syndrome had apnea"
  #
  # kind      - the type of both: "disease"
  # predicate - what the first is to the second: "has_phenotype"
  # before    - Regexp of the words just before the name that was studied: "adults with"
  # after     - Regexp of the words just after it: "patients"; nil: there are none
  # apart     - Regexp of what between the two sets them apart, tried on lower-cased
  #             text: "rather than"; nil: nothing does
  class Cohort < Value.define(:kind, :predicate, :before, after: nil, apart: nil)
    # @return [Array<String>] what is not possible, in words
    def problems
      wrong = { before:, after:, apart: }.reject { |name, pattern| pattern.is_a?(Regexp) || (pattern.nil? && name != :before) }.keys
      [ *("the cohort has no kind" if kind.to_s.empty?), *("the cohort has no predicate" if predicate.to_s.empty?), *wrong.map { "#{it} of the cohort is no Regexp" } ]
    end
  end

  # How relations are read from the wording between two names
  #
  # cues         - Array of Cue in order: the first that fits wins, so a surer one
  #                comes before a vaguer one. A predicate may have any number, in both directions.
  # cohort       - Cohort, or nil when nobody is studied
  # skip_subject - Regexp of names that are no subject, or nil
  # denial       - Regexp of the words that make a cue say the opposite, tried on lower-cased text
  # labels       - Hash: predicate => how a person says it, where that is not its name with spaces
  # tried        - how the cues did when somebody checked them by hand, in whole sentences; nil: nobody did
  class Relations < Value.define(cues: [], cohort: nil, skip_subject: nil, denial: /\b(?:no|not|without|neither|nor|never|cannot)\b|n't\b/, labels: {}, tried: nil)
    # @return [Array<String>] what is not possible, in words
    def problems
      patterns = { skip_subject:, denial: }
      patterns.delete(:skip_subject) unless skip_subject
      cues.flat_map(&:problems) + cohort_problems + patterns.reject { |_, pattern| pattern.is_a?(Regexp) }.map { |name, _| "#{name} is no Regexp" }
    end

    # @return [Array<String>] every predicate that it can read, or has words for
    def predicates = [ *cues.map(&:predicate), *cohort&.predicate, *labels.keys ].map(&:to_s).uniq

    # @param predicate [String, Symbol]
    # @return [String] as a person says it
    def label(predicate) = predicate.to_s.then { labels.fetch(it, it.tr("_", " ")) }

    private

    def cohort_problems
      return [] if cohort.nil?

      cohort.is_a?(Cohort) ? cohort.problems : [ "cohort is no Cohort" ]
    end
  end
end
