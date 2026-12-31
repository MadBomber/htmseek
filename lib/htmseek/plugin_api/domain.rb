# frozen_string_literal: true

module Htmseek
  # A kind of name that the domain's profile extracts
  #
  # type  - as the profile calls it: "gene"
  # place - its place in the palette of eight, 1 to 8; nil: drawn neutral, and no robot asks for it. Never a colour.
  # asked - what the robots call them: "drugs and chemicals"; nil: the plural
  class EntityKind < Value.define(:type, :label, :plural, place: nil, asked: nil)
    PLACES = 1..8

    # @return [String]
    def asked = super || plural.downcase
    # @return [Boolean] whether the palette has that place
    def placeable? = place.nil? || (place.is_a?(Integer) && PLACES.cover?(place))
  end

  # A list of terms that somebody else keeps, such as the headings of a library
  #
  # item    - what one of them is called: "heading"
  # address - where a code is explained, %s being the code; nil: nowhere
  # prefix  - what its tags begin with, or nil
  # open    - whether anybody may add a term, as with free tags; it then needs a prefix, to keep its
  #           tags apart from all others. Not used until step 6.2 is done
  class Vocabulary < Value.define(:name, :title, item: "term", address: nil, prefix: nil, open: false)
    # Of lower case letters, digits and -, in one part or several with : between them, as HTM's tags are
    PREFIX = /\A[a-z0-9-]+(?::[a-z0-9-]+)*\z/

    # @return [Array<String>] what is not possible, in words
    def problems
      [ *("has an open that is neither true nor false" unless [ true, false ].include?(open)),
        *("is open, but has no prefix of lower case letters, digits and -" if open == true && !prefix.to_s.match?(PREFIX)) ]
    end
  end

  # How a collection's documents are read
  #
  # profiles    - Array of the names of HTM profiles: HTM's own, the plugin's, or those of another plugin
  # profile_dir - Pathname of the folder with the profiles that the plugin brings; nil: it brings none
  # authorities - Hash: name of an authority of the profile => its title
  # briefing    - Briefing, for the robots; offers - Array of Offer, the surest first; none: one of the kinds in their places
  class Domain < Value.define(:name, :title, :profiles, profile_dir: nil, kinds: [], relations: Relations.new, wording: Wording.new,
                              questions: [], authorities: {}, vocabularies: [], briefing: Briefing.new, offers: [])
    # @return [Array<String>] what is not possible, in words
    def problems = place_problems + relations.problems + briefing.problems + (questions + offers).flat_map(&:problems)

    # @return [Array<Offer>] never none, unless no kind has a place
    def offers
      given = super
      return given if given.any?

      placed.map { Offer.new(text: "What do the #{wording.noun} say about %s and %s?", of: :topic, beside: it.type) }
    end

    # @return [Array<EntityKind>] those with a place, in the order of the palette: what is drawn and asked for
    def placed = kinds.select(&:place).sort_by(&:place)

    # @param type [String]
    # @return [EntityKind, nil]
    def kind(type) = kinds.find { it.type == type }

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
