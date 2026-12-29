# frozen_string_literal: true

require "digest"
require_relative "registry/plugin"
require_relative "registry/catalogue"
require_relative "registry/ground"
require_relative "registry/plugin_check"
require_relative "registry/claim"
require_relative "registry/prefixes"
require_relative "registry/check"

module Htmseek
  # What is installed. Every query returns values and touches no database.
  # Domains are named by a String, and kinds: are the kinds of the sources a
  # collection has.
  class Registry
    include Catalogue

    # @return [Array<Plugin>] in the order they were loaded, the core first
    attr_reader :plugins

    def initialize
      @plugins = []
    end

    # @param gem [String] "htmseek-pubmed"
    # @param title [String] for people
    # @param role [String] what it does, in one line
    # @yieldparam plugin [Registration]
    # @return [Plugin]
    # @raise [PluginError] for a class that lacks what its hook asks for, or a settings file that cannot be read
    def register(gem, title:, role: "", &)
      given = Registration.new.tap(&).given
      Plugin.new(gem:, title:, role:, **given).tap { plugins << it }
    end

    # @return [Registry] itself, when the plugins go together
    # @raise [PluginError] naming everything that does not, and whose it is
    def check!
      problems = Check.new(plugins).problems
      raise PluginError, problems.join("\n") if problems.any?

      self
    end

    # @return [Array<String>] what does not go together quite, and does no harm: a sentence for each, naming the plugins
    def warnings = Check.new(plugins).warnings

    # The enrichers that run in a collection, and why
    #
    # @param collection [Hash] domain: String and kinds: Array<String>
    # @return [Array<Array(Class, String)>]
    def enrichers_for(**collection) = ground(**collection).enrichers

    # @param kinds [Array<String>]
    # @return [Array<Facet>] each key once
    def facets_for(kinds:) = ground(domain: nil, kinds:).facets

    # @param collection [Hash] domain: String and kinds: Array<String>
    # @return [Array<Vocabulary>] the domain's first, each name once
    def vocabularies_for(**collection) = ground(**collection).vocabularies

    # @param kinds [Array<String>]
    # @return [Origin] corpus: and text:, see SourceInfo
    def origin_of(kinds:) = ground(domain: nil, kinds:).origin

    # @return [String] another one when a plugin comes or goes, or declares something else to count by
    def digest = Digest::SHA256.hexdigest(plugins.map(&:countable).inspect)

    # @param kind [String] of a source
    # @return [String, nil] the version of the gem that brings it; nil for one that is a folder of the application
    def version_of(kind) = Gem.loaded_specs[plugins.find { it.kinds.include?(kind) }&.gem]&.version&.to_s

    # @param slot [Symbol] one of View::SLOTS
    # @param collection [Hash] domain: String and kinds: Array<String>
    # @return [Array<View>] in their order
    def views(slot, **collection) = ground(**collection).views(slot)

    private

    def ground(**) = Ground.new(**, registry: self)
  end
end
