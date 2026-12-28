# frozen_string_literal: true

module Htmseek
  # A kind of name that the domain's profile extracts
  #
  # type  - as the profile calls it: "gene"
  # place - its place in the palette of eight, 1 to 8; nil: drawn neutral. Never a colour.
  class EntityKind < Value.define(:type, :label, :plural, place: nil)
    PLACES = 1..8
    # @return [Boolean] whether the palette has that place
    def placeable? = place.nil? || (place.is_a?(Integer) && PLACES.cover?(place))
  end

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

  # How relations are read from the wording between two names
  #
  # cues         - Array of Cue in order: the first that fits wins, so a surer one
  #                comes before a vaguer one. A predicate may have any number, in both directions.
  # cohort       - Regexp of the words that make a name the people studied, or nil
  # skip_subject - Regexp of names that are no subject, or nil
  class Relations < Value.define(cues: [], cohort: nil, skip_subject: nil)
    # @return [Array<String>] what is not possible, in words
    def problems
      patterns = { cohort:, skip_subject: }.compact
      cues.flat_map(&:problems) + patterns.reject { |_, pattern| pattern.is_a?(Regexp) }.map { |name, _| "#{name} is no Regexp" }
    end
  end

  # The words of the pages and of the robots. A word that is nil has no
  # neutral form: the sentence that needs it is left out.
  #
  # reader    - who asks: "medical researcher"
  # documents - what is read, in the plural: "medical articles"
  # mentions  - what is named in them, in the plural: "genes, diseases and drugs"
  # examples  - Array of searches and questions to try
  # subject   - what a question may be about: "medicine"; nil: anything
  # corpus    - what the documents are only a part of: "PubMed"; nil: nothing that has a name
  Wording = Value.define(reader: "reader", documents: "documents", mentions: "names", examples: [], subject: nil, corpus: nil)

  # A question that the relations can answer
  #
  # pattern - Regexp that recognises it, with the name in a capture called name: /\Awhat treats (?<name>.+?)\??\z/i
  # asks    - the type of the name that is in the question, and answers the type of what is looked for
  # text    - the question as it is offered, %s being the name: "What treats %s?"
  class QuestionForm < Value.define(:pattern, :asks, :answers, :text)
    # @param question [String]
    # @return [String, nil] the name it asks about; nil when it is another question
    def name_in(question) = pattern.match(question)&.[]("name")

    # @return [Array<String>] what is not possible, in words
    def problems
      wrong = if !named? then 'has no named capture "name"'
      elsif !text.include?("%s") then "has a text without %s"
      elsif name_in(text.sub("%s", "x")) != "x" then "does not recognise its own text"
      end
      [ *("the question #{text.inspect} #{wrong}" if wrong) ]
    end

    private

    def named? = pattern.is_a?(Regexp) && pattern.names.include?("name")
  end

  # A list of terms that somebody else keeps: MeSH
  #
  # item    - what one of them is called: "heading"
  # address - where a code is explained, %s being the code; nil: nowhere
  # prefix  - what its tags begin with, or nil
  Vocabulary = Value.define(:name, :title, item: "term", address: nil, prefix: nil)

  # How a collection's documents are read
  #
  # profiles    - Array of the names of HTM profiles: HTM's own, the plugin's, or those of another plugin
  # profile_dir - Pathname of the folder with the profiles that the plugin brings; nil: it brings none
  # authorities - Hash: name of an authority of the profile => its title
  class Domain < Value.define(:name, :title, :profiles, profile_dir: nil, kinds: [], relations: Relations.new, wording: Wording.new,
                              questions: [], authorities: {}, vocabularies: [])
    # @return [Array<String>] what is not possible, in words
    def problems = place_problems + relations.problems + questions.flat_map(&:problems)

    # @return [Array<String>] the kinds whose place cannot be used, in words
    def place_problems
      wrong = kinds.reject(&:placeable?).map { "gives #{it.type} the place #{it.place.inspect}, which is not 1 to 8" }
      twice = kinds.select(&:place).group_by(&:place).values.reject(&:one?)
      wrong + twice.map { |sharing| "gives place #{sharing.first.place} to #{sharing.map(&:type).join(" and ")}" }
    end

    # @return [Array<Pathname>] the profile files the plugin brings
    def files = profile_dir ? Pathname(profile_dir).glob("*.{yml,yaml}").sort : []
  end
end
