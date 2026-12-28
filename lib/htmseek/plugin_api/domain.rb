# frozen_string_literal: true

module Htmseek
  # A kind of name that the domain's profile extracts
  #
  # type  - as the profile calls it: "gene"
  # place - its place in the palette of eight, 1 to 8; nil: drawn neutral. Never a colour.
  class EntityKind < Data.define(:type, :label, :plural, :place)
    PLACES = 1..8

    def initialize(type:, label:, plural:, place: nil) = super

    # @return [Boolean] whether the palette has that place
    def placeable? = place.nil? || (place.is_a?(Integer) && PLACES.cover?(place))
  end

  # How relations are read from the wording between two names
  #
  # cues         - Hash: predicate => Regexp
  # cohort       - Regexp of the words that make a name the people studied, or nil
  # skip_subject - Regexp of names that are no subject, or nil
  # reversed     - Array of the predicates whose cue names the object first
  class Relations < Data.define(:cues, :cohort, :skip_subject, :reversed)
    def initialize(cues: {}, cohort: nil, skip_subject: nil, reversed: []) = super
  end

  # The words of the pages and of the robots
  #
  # reader    - who asks: "medical researcher"
  # documents - what is read, in the plural: "medical articles"
  # mentions  - what is named in them, in the plural: "genes, diseases and drugs"
  # examples  - Array of searches and questions to try
  class Wording < Data.define(:reader, :documents, :mentions, :examples)
    def initialize(reader: "reader", documents: "documents", mentions: "names", examples: []) = super
  end

  # A question that the relations can answer
  #
  # pattern - Regexp that recognises it
  # asks    - the type of the name that is in the question, and answers the type of what is looked for
  # text    - the question as it is offered, %s being the name: "What treats %s?"
  QuestionForm = Data.define(:pattern, :asks, :answers, :text)

  # A list of terms that somebody else keeps: MeSH
  #
  # item    - what one of them is called: "heading"
  # address - where a code is explained, %s being the code; nil: nowhere
  # prefix  - what its tags begin with, or nil
  class Vocabulary < Data.define(:name, :title, :item, :address, :prefix)
    def initialize(name:, title:, item: "term", address: nil, prefix: nil) = super
  end

  # How a collection's documents are read
  #
  # profiles    - Array of the names of HTM profiles
  # profile_dir - Pathname of the plugin's own profiles; nil when HTM brings them
  # authorities - Hash: name of an authority of the profile => its title
  class Domain < Data.define(:name, :title, :profiles, :profile_dir, :kinds, :relations, :wording,
                             :questions, :authorities, :vocabularies)
    DEFAULTS = { profile_dir: nil, kinds: [].freeze, relations: Relations.new, wording: Wording.new,
                questions: [].freeze, authorities: {}.freeze, vocabularies: [].freeze }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)

    # @return [Array<String>] the kinds whose place cannot be used, in words
    def problems
      wrong = kinds.reject(&:placeable?).map { "gives #{it.type} the place #{it.place.inspect}, which is not 1 to 8" }
      twice = kinds.select(&:place).group_by(&:place).values.reject(&:one?)
      twice = twice.map { |sharing| "gives place #{sharing.first.place} to #{sharing.map(&:type).join(" and ")}" }
      (wrong + twice).map { "The domain #{name.inspect} #{it}" }
    end

    # @return [Array<Pathname>] the profile files the plugin brings
    def files = profile_dir ? Pathname(profile_dir).glob("*.{yml,yaml}").sort : []

    # @return [Array<String>] the profiles that HTM must bring
    def bundled = profiles - files.map { it.basename(".*").to_s }
  end
end
