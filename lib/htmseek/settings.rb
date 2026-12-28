# frozen_string_literal: true

module Htmseek
  # What the settings are now. Saved values and those of an attached source
  # come with the settings table; until then the environment answers, and else
  # the defaults of the settings files.
  module Settings
    # A value that a setting cannot have. The message is for the person who gave it.
    class Invalid < StandardError; end

    # There is no such section, or no such setting in it
    class Unknown < KeyError; end

    # Nothing can be saved before the settings table is there
    class Unsaved < NotImplementedError; end

    module_function

    # @param section [String]
    # @param key [String]
    # @param source [Object, nil] the attached source it is for. Has no effect until sources have values of their own
    # @param registry [Registry]
    # @param env [Hash] such as ENV
    # @return [Integer, Boolean, String] the typed value
    # @raise [Unknown]
    # @raise [Invalid] when the environment holds something else
    def get(section, key, source: nil, registry: Htmseek.registry, env: ENV)
      setting(section, key, registry).value_in(env)
    end

    # @param name [String]
    # @param source [Object, nil] as for get
    # @param registry [Registry]
    # @param env [Hash]
    # @return [Hash{String => Object}] key => typed value, as it is handed to plugins
    # @raise [Unknown]
    # @raise [Invalid]
    def section(name, source: nil, registry: Htmseek.registry, env: ENV)
      find(name, registry).keys.to_h { [ it.key, it.value_in(env) ] }
    end

    # Saves a value. It is checked already, but there is nowhere to save it yet.
    #
    # @param section [String]
    # @param key [String]
    # @param value [Object] typed, or as a form sends it
    # @param by [String] email of who changes it
    # @raise [Unknown]
    # @raise [Invalid]
    # @raise [Unsaved] always, when nothing else is wrong
    def set(section, key, value, by:)
      typed = setting(section, key).cast(value)
      raise Unsaved, "#{section} #{key} cannot be set to #{typed.inspect} for #{by}: there is no settings table yet"
    end

    # Goes back to the default. There is nothing to go back from yet.
    #
    # @param section [String]
    # @param key [String]
    # @raise [Unknown]
    # @raise [Unsaved] always, when the setting is known
    def reset(section, key)
      raise Unsaved, "#{section} #{setting(section, key).key} cannot be reset: there is no settings table yet"
    end

    # @param section [String]
    # @param key [String]
    # @param registry [Registry]
    # @return [Setting]
    # @raise [Unknown]
    def setting(section, key, registry = Htmseek.registry)
      find(section, registry).setting(key) || raise(Unknown, "The settings of #{section} have no #{key.inspect}")
    end

    # @param name [String]
    # @param registry [Registry]
    # @return [Section]
    # @raise [Unknown]
    def find(name, registry)
      registry.settings.find { it.name == name } || raise(Unknown, "There are no settings for #{name.inspect}")
    end
  end
end
