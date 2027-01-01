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
  # shortest     - the fewest hours that may be chosen between readings: 1/12r is 5 minutes, and nothing is less.
  #                A reading that broke off in fetch may be tried again sooner, but not within an hour where this is longer
  # format       - how its texts are written, :plain or :markdown. One in Markdown is drawn in the drawer, and a
  #                passage of it in the results has no signs (Htmseek::Markdown). What is stored is the same
  # corpus       - what its documents are only a part of, such as the library they are from; nil: nothing that has a name
  # text         - what the text of one is called: "abstract"
  # limit_setting - the key, among the plugin's settings for this kind, of how many new documents
  #                 are taken in one reading; nil: all
  class SourceInfo < Value.define(:kind, :title, :description, :noun, :where_label, where_hint: "",
                                  key_scope: :collection, when_changed: "keep a version", when_deleted: "keep", every: 24, limit_setting: nil, corpus: nil, text: "document",
                                  shortest: 6, format: :plain)
    CHOICES = {
      key_scope:    %i[collection source],
      when_changed: [ "keep a version", "replace" ],
      when_deleted: %w[keep forget],
      format:       %i[plain markdown]
    }.freeze
    WORDS = %i[title description noun where_label text].freeze

    # @return [String] what it is known by, as other things that are registered
    def name = kind

    # @return [Array<String>] what is missing or not possible, in words
    def problems
      [ *("kind must be lower case letters, digits and _" unless kind.to_s.match?(/\A[a-z][a-z0-9_]*\z/)),
        *WORDS.filter_map { "#{it} is empty" if to_h[it].to_s.strip.empty? },
        *CHOICES.filter_map { |name, choices| "#{name} must be one of #{choices.join(", ")}" unless choices.include?(to_h[name]) },
        *("every must be more than 0 hours" unless every.to_f.positive?),
        *("shortest must be a number of hours, more than 0" unless shortest.is_a?(Numeric) && shortest.positive?),
        *("limit_setting must be the key of a setting" unless limit_setting.nil? || limit_setting.is_a?(String)) ]
    end

    # @param section [Section] the settings of this kind
    # @return [Array<String>] what keeps the limit from being read there, in words
    def limit_problems(section)
      return [] if limit_setting.nil?

      setting = section.setting(limit_setting)
      lacking = if setting&.type != "integer" then "is no integer among its settings"
      elsif !setting.per_source then "is not per_source, so no source could have its own"
      end
      lacking ? [ "The source #{kind.inspect}: limit_setting #{limit_setting.inspect} #{lacking}" ] : []
    end

    # @param settings [Hash] of this kind, for the source that is read
    # @return [Integer, nil] how many new documents one reading takes; nil: all
    def limit(settings) = settings[limit_setting]
  end

  # What the class of a source inherits from. It only fetches: it never sees the
  # database, HTM or a collection, and what is new, changed or gone is decided
  # by the core.
  #
  # The class says:
  #
  #   .about -> SourceInfo              the same every time
  #   .check(where) -> Array<String>    what is wrong with a place, in words; no network
  #   .place(where) -> String           only when one place may be written in several ways
  #   #list -> Listing                  what is there now
  #   #fetch(entry) -> Document         not asked for an entry that brings its document
  #
  # list and fetch raise Unavailable to have the whole reading tried again
  # later, and fetch raises Gone when the document no longer exists. Any other
  # error fails that one document.
  class Source
    CLASS_METHODS    = %i[check].freeze
    INSTANCE_METHODS = %i[list fetch].freeze
    INFO             = SourceInfo

    # What tells two places apart. A source whose addresses may be written in
    # several ways has its own, so that nobody attaches the same place twice.
    #
    # @param where [String]
    # @return [String]
    def self.place(where) = where.to_s.strip

    # @return [Attached]
    attr_reader :attached

    # @param attached [Attached]
    def initialize(attached)
      @attached = attached
    end
  end
end
