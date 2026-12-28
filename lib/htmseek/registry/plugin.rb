# frozen_string_literal: true

module Htmseek
  class Registry
    # A plugin that is installed: who it is, and all it brings, each an Array
    class Plugin < Data.define(:gem, :title, :role, :sources, :enrichers, :domains, :themes, :facets, :views,
                               :vocabularies, :sections, :assets, :extensions, :tables, :engines)
      BRINGS = (members - %i[gem title role]).freeze

      # Heading on the Plugins page => what puts a plugin under it
      GROUPS = { "Sources" => :sources, "Domains" => :domains, "Themes" => :themes, "Extensions" => :extensions }.freeze

      # What a hook does, as the Plugins page says it => the names of what it was given
      HOOKS = {
        "Fetches"      => ->(plugin) { plugin.sources.map { it.about.noun } },
        "Enriches"     => ->(plugin) { plugin.enrichers.map { it.about.title } },
        "Reads as"     => ->(plugin) { plugin.domains.map(&:title) },
        "Looks"        => ->(plugin) { plugin.themes.map(&:title) },
        "Extends"      => ->(plugin) { plugin.extensions.map(&:title) },
        "Facets"       => ->(plugin) { plugin.facets.map(&:label) },
        "Vocabularies" => ->(plugin) { plugin.known_vocabularies.map(&:title) },
        "Shows"        => ->(plugin) { plugin.views.map(&:title) },
        "Settings"     => ->(plugin) { plugin.settings.map(&:title) },
        "Tables"       => ->(plugin) { plugin.tables.map { "#{it.prefix}_*" } }
      }.freeze

      def initialize(gem:, title:, role:, **given)
        super(gem:, title:, role:, **BRINGS.to_h { [ it, given.fetch(it, []).dup.freeze ] })
      end

      # @return [String] its short name, in addresses and in the ids of its views: "pubmed"
      def name = gem.delete_prefix("htmseek-")

      # @return [Array<String>] the headings it goes under
      def groups = GROUPS.filter_map { |heading, kind| heading if public_send(kind).any? }

      # @return [Hash{String => String}] what it does => to or with what, only what it brings
      def hooks = HOOKS.transform_values { it.call(self).join(", ") }.reject { |_, names| names.empty? }

      # @return [Array<String>] the kinds of its sources
      def kinds = sources.map { it.about.kind }

      # @return [Array<Vocabulary>] those of its domains, and those its sources fill
      def known_vocabularies = domains.flat_map(&:vocabularies) + vocabularies

      # @param kinds [Array<String>]
      # @return [Boolean] whether its facets and vocabularies are for such documents: those of a plugin
      #   with sources are for theirs, those of any other for all
      def serves?(kinds) = sources.empty? || self.kinds.intersect?(kinds)

      # @return [Array<Section>] its sections, and one for each source, with what the core adds
      def settings
        sections.reject { kinds.include?(it.name) } + sources.map(&:about).map { Section.for_source(it, section(it.kind)) }
      end

      # @param name [String]
      # @return [Section, nil] as the plugin defined it
      def section(name) = sections.find { it.name == name }

      # @return [Array<String>] the settings sections that are its own, twice when it defines one twice
      def section_names = sections.map(&:name).then { it + (kinds - it) }

      # @return [Array<String>] what is wrong in it by itself, whatever else is installed
      def problems
        wrong = domains.flat_map(&:problems) + facets.select(&:reserved?).flat_map(&:problems) + settings.flat_map(&:repeats)
        wrong.map { "#{it} (#{gem})" }
      end
    end
  end
end
