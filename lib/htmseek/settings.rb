# frozen_string_literal: true

require "uri"

module Htmseek
  # What the settings are now. The first that has a value wins: the attached
  # source's own (only of a setting that may be set for one source), the saved
  # one, the environment variable, the default of the section's file.
  #
  # Nothing is kept: a change is read the next time somebody asks. A value that
  # was saved and no longer fits its definition is passed over.
  #
  # There are no secrets here; they stay in the environment.
  module Settings
    # A value that a setting cannot have. The message is for the person who gave it.
    class Invalid < StandardError; end

    # There is no such section, or no such setting in it
    class Unknown < KeyError; end

    # There is nowhere to save: no application, only its plain Ruby
    class Unsaved < NotImplementedError; end

    %w[store layers row submission overrides field].each { require_relative "settings/#{it}" }

    # @return [#rows, #write, #delete, #transaction] where saved values are; the application says, see Store
    def self.store = @store ||= Store::None.new

    def self.store=(store)
      @store = store
    end

    module_function

    # @param section [String]
    # @param key [String]
    # @param source [#overrides, nil] the attached source it is for
    # @param registry [Registry]
    # @param env [Hash] such as ENV
    # @param store [#rows]
    # @return [Integer, Boolean, String] the typed value
    # @raise [Unknown]
    # @raise [Invalid] when the environment holds something else, and nothing comes before it
    def get(section, key, source: nil, registry: Htmseek.registry, env: ENV, store: Settings.store)
      definition = setting(section, key, registry)
      Layers.for(section, source:, store:, env:).value(definition)
    end

    # @param name [String]
    # @param source [#overrides, nil] as for get
    # @return [Hash{String => Object}] key => typed value, as it is handed to plugins
    # @raise [Unknown]
    # @raise [Invalid]
    def section(name, source: nil, registry: Htmseek.registry, env: ENV, store: Settings.store)
      keys   = find(name, registry).keys
      layers = Layers.for(name, source:, store:, env:)
      keys.to_h { [ it.key, layers.value(it) ] }
    end

    # Saves a value for the whole installation
    #
    # @param section [String]
    # @param key [String]
    # @param value [Object] typed, or as a form sends it
    # @param by [String] email of who changes it
    # @return [Object] the typed value
    # @raise [Unknown]
    # @raise [Invalid]
    # @raise [Unsaved]
    def set(section, key, value, by:, registry: Htmseek.registry, store: Settings.store)
      typed = setting(section, key, registry).cast(value)
      store.write(section, key, typed, by: signature(by))
      typed
    end

    # Saves several of one section, key => value: all of them, or none
    #
    # @raise [Unknown]
    # @raise [Invalid] before anything is written
    def set_all(section, changes, by:, registry: Htmseek.registry, store: Settings.store)
      email = signature(by)
      typed = changes.to_h { |key, value| [ key, setting(section, key, registry).cast(value) ] }
      store.transaction { typed.each { |key, value| store.write(section, key, value, by: email) } }
    end

    # Forgets the saved value, so that the environment or the default answers
    #
    # @raise [Unknown]
    # @raise [Unsaved]
    def reset(section, key, registry: Htmseek.registry, store: Settings.store)
      store.delete(section, setting(section, key, registry).key)
    end

    # @return [Setting] the definition
    # @raise [Unknown]
    def setting(section, key, registry = Htmseek.registry)
      find(section, registry).setting(key) || raise(Unknown, "The settings of #{section} have no #{key.inspect}")
    end

    # @return [Section]
    # @raise [Unknown]
    def find(name, registry = Htmseek.registry)
      registry.settings.find { it.name == name } || raise(Unknown, "There are no settings for #{name.inspect}")
    end

    # @param by [Object]
    # @return [String] the email address
    # @raise [Invalid]
    def signature(by)
      email = by.to_s
      raise Invalid, "Who changes a setting is named by an email address, not #{by.inspect}" unless email.match?(URI::MailTo::EMAIL_REGEXP)

      email
    end
  end
end
