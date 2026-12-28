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

    module_function

    # @param section [String]
    # @param key [String]
    # @param registry [Registry]
    # @param env [Hash] such as ENV
    # @return [Integer, Boolean, String] the typed value
    # @raise [Unknown]
    # @raise [Invalid] when the environment holds something else
    def get(section, key, registry: Htmseek.registry, env: ENV)
      setting = find(section, registry).setting(key) || raise(Unknown, "The settings of #{section} have no #{key.inspect}")
      setting.value_in(env)
    end

    # @param name [String]
    # @param registry [Registry]
    # @param env [Hash]
    # @return [Hash{String => Object}] key => typed value, as it is handed to plugins
    # @raise [Unknown]
    # @raise [Invalid]
    def section(name, registry: Htmseek.registry, env: ENV)
      find(name, registry).keys.to_h { [ it.key, it.value_in(env) ] }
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
