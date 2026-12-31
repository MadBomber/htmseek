# frozen_string_literal: true

module Htmseek
  # One typed value that tunes behaviour, as a settings file defines it
  #
  # title      - what a page calls it; nil: its key. Not shown until step 6.2 is done
  # type       - integer, boolean, string, time or choice
  # min, max   - of an integer
  # choices    - Array of String, of a choice
  # per_source - whether an attached source may have its own
  # env        - the environment variable that takes the place of the default
  # restart    - whether a change needs a restart
  # wired      - false while no code reads it; the Settings page then says so
  class Setting < Value.define(:key, :type, :default, help: nil, min: nil, max: nil, choices: nil, per_source: false, env: nil, restart: false, wired: true, title: nil)
    SWITCH = { "true" => true, "1" => true, "false" => false, "0" => false }.freeze

    # type => what makes a typed value of what a file, a form or the environment holds; nil when it is none
    CASTS = {
      "integer" => ->(value) { Integer(value.to_s, 10, exception: false) },
      "boolean" => ->(value) { SWITCH[value.to_s] },
      "string"  => ->(value) { value if value.is_a?(String) },
      "time"    => ->(value) { value if value.to_s.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/) },
      "choice"  => ->(value) { value if value.is_a?(String) }
    }.freeze
    WORDS = { "integer" => "a whole number", "boolean" => "true or false", "string" => "text",
              "time" => 'a time such as "04:00"', "choice" => "text" }.freeze

    # @param value [Object] from a file, a form or the environment
    # @return [Integer, Boolean, String]
    # @raise [Settings::Invalid] saying what is wrong
    def cast(value)
      typed = CASTS.fetch(type).call(value)
      wrong = typed.nil? ? "must be #{WORDS[type]}" : misfit(typed)
      raise Settings::Invalid, "#{key} #{wrong}" if wrong

      typed
    end

    # @param environment [Hash] such as ENV
    # @return [Integer, Boolean, String] what the environment says, else the default
    # @raise [Settings::Invalid]
    def value_in(environment)
      given = environment.fetch(env.to_s, "")
      cast(given.empty? ? default : given)
    end

    # @return [Array<String>] what is wrong with the definition, in words
    def problems
      return [ "#{key} has the unknown type #{type.inspect}" ] unless CASTS.key?(type)

      misplaced.map { "#{key} #{it}" }.then { it.empty? ? default_problems : it }
    end

    private

    # What a typed value breaks, or nil
    def misfit(typed)
      return ("must be one of #{choices.join(", ")}" unless choices.include?(typed)) if type == "choice"

      if min && typed < min then "must be #{min} or more"
      elsif max && typed > max then "must be #{max} or less"
      end
    end

    # Options that are missing, or do not go with the type
    def misplaced
      limits = [ min, max ].compact
      listed = choices.is_a?(Array) && choices.any? && choices.all?(String)
      [ *("needs choices, a list of texts" if type == "choice" && !listed),
        *("has choices, which only a choice has" if type != "choice" && choices),
        *("has a min or max, which only an integer has" if type != "integer" && limits.any?),
        *("has a min or max that is no whole number" unless limits.all?(Integer)),
        *("has a wired that is neither true nor false" unless [ true, false ].include?(wired)),
        *("has a title that is no text" unless title.nil? || (title.is_a?(String) && !title.strip.empty?)) ]
    end

    def default_problems
      cast(default)
      []
    rescue Settings::Invalid => e
      [ "default of #{e.message}" ]
    end
  end
end
