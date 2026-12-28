# frozen_string_literal: true

module Htmseek
  # What a kind of source says about itself
  #
  # kind         - its name in the tables and the settings: "pubmed"
  # noun         - what one attaches, in the plural: "saved searches"
  # where_label  - what the field for its place is called, and where_hint what helps to fill it
  # key_scope    - :collection when the same key in two sources is one document, :source when it is two
  # when_changed - what happens to a changed document unless a setting says otherwise
  # when_deleted - and to a deleted one
  # every        - hours between readings, unless the attached source says otherwise
  class SourceInfo < Data.define(:kind, :title, :description, :noun, :where_label, :where_hint,
                                 :key_scope, :when_changed, :when_deleted, :every)
    CHOICES = {
      key_scope:    %i[collection source],
      when_changed: [ "keep a version", "replace" ],
      when_deleted: %w[keep forget]
    }.freeze
    WORDS = %i[title description noun where_label].freeze

    DEFAULTS = { key_scope: :collection, when_changed: "keep a version", when_deleted: "keep", where_hint: "", every: 24 }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)

    # @return [Array<String>] what is missing or not possible, in words
    def problems
      [ *("kind must be lower case letters, digits and _" unless kind.to_s.match?(/\A[a-z][a-z0-9_]*\z/)),
        *WORDS.filter_map { "#{it} is empty" if to_h[it].to_s.strip.empty? },
        *CHOICES.filter_map { |name, choices| "#{name} must be one of #{choices.join(", ")}" unless choices.include?(to_h[name]) },
        *("every must be more than 0 hours" unless every.to_f.positive?) ]
    end
  end

  # What the class of a source inherits from. It only fetches: it never sees the
  # database, HTM or a collection, and what is new, changed or gone is decided
  # by the core.
  #
  # The class says:
  #
  #   .about -> SourceInfo              the same every time
  #   .check(where) -> Array<String>    what is wrong with a place, in words; no network
  #   #list -> Listing                  what is there now
  #   #fetch(entry) -> Document         not asked for an entry that brings its document
  #
  # list and fetch raise Unavailable to have the whole reading tried again
  # later, and fetch raises Gone when the document no longer exists. Any other
  # error fails that one document.
  class Source
    CLASS_METHODS    = %i[about check].freeze
    INSTANCE_METHODS = %i[list fetch].freeze

    # @return [Attached]
    attr_reader :attached

    # @param attached [Attached]
    def initialize(attached)
      @attached = attached
    end
  end
end
