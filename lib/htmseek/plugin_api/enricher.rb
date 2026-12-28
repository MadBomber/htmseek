# frozen_string_literal: true

module Htmseek
  # What an enricher says about itself
  #
  # kinds           - the kinds of source whose documents it works on; nil: any
  # needs_domain    - the name of the domain a collection must have; nil: any
  # needs_extension - the name of an extension that must be installed; nil: none
  # batch           - how many documents it takes at once
  # every           - hours before it is asked again for what it said :later to
  #
  # There is no name of a settings section here: an enricher is handed the section
  # of its plugin (Registry#settings_of), with the values of the source its
  # documents come from where that source has its own.
  class EnricherInfo < Value.define(:name, :title, :description, kinds: nil, needs_domain: nil, needs_extension: nil, batch: 1, every: 24)
    # @return [Array<String>] what is missing or not possible, in words
    def problems
      [ *%i[name title description].filter_map { "#{it} is empty" if to_h[it].to_s.strip.empty? },
        *("kinds is empty: nil means any" if kinds&.empty?),
        *("batch must be 1 or more" unless batch.is_a?(Integer) && batch.positive?),
        *("every must be more than 0 hours" unless every.to_f.positive?) ]
    end
  end

  # What the class of an enricher inherits from: it asks somebody for more about
  # documents that are stored, and returns what it heard. The core knows which
  # documents still need it, and does all the writing.
  #
  # The class says:
  #
  #   .about -> EnricherInfo
  #   #call(stored_list) -> { id => Enrichment | :later }
  #
  # :later means nothing yet, ask again after +every+ hours; so does an id that is left out.
  class Enricher
    CLASS_METHODS    = [].freeze
    INSTANCE_METHODS = %i[call].freeze
    INFO             = EnricherInfo

    # @return [Hash] the settings of its plugin, String keys, frozen
    attr_reader :settings

    # @param settings [Hash] the settings section of its plugin; empty when that has none
    def initialize(settings = {})
      @settings = Value.frozen(settings)
    end

    # @param _stored [Stored]
    # @return [Boolean] false: it is done without a call
    def needs?(_stored) = true
  end
end
