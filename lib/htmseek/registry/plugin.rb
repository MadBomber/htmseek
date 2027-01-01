# frozen_string_literal: true

module Htmseek
  class Registry
    # A plugin that is installed: who it is, all it brings, and the names of the plugins it needs, each an Array
    class Plugin < Value.define(:gem, :title, :role, sources: [], enrichers: [], domains: [], themes: [], facets: [], views: [],
                                vocabularies: [], sections: [], assets: [], extensions: [], tables: [], engines: [], needs: [])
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

      # The files of every plugin are served from the root of the site, and of two at one address the first wins.
      #
      # @param folders [Array<Pathname>] that are served
      # @param name [String] the short name of the plugin that they are of
      # @return [Array<String>] the files in them that are not below plugins/<name>/, from their folder, sorted
      def self.astray(folders, name)
        folders.flat_map { |folder| folder.glob("**/*").select(&:file?).map { it.relative_path_from(folder).to_s } }.reject { it.start_with?("plugins/#{name}/") }.sort
      end

      # @return [String] its short name, in addresses and in the ids of its views: "pubmed"
      def name = gem.delete_prefix("htmseek-")

      # @return [Array<String>] the headings it goes under
      def groups = GROUPS.filter_map { |heading, kind| heading if public_send(kind).any? }

      # @return [Hash{String => String}] what it does => to or with what, only what it brings
      def hooks = HOOKS.transform_values { it.call(self).join(", ") }.reject { |_, names| names.empty? }

      # @return [Array<String>] the kinds of its sources
      def kinds = sources.map { it.about.kind }

      # @return [Array] what it declares that documents are counted by
      def countable = [ gem, facets.map { it.to_h.slice(:key, :label, :type, :narrow) }, known_vocabularies, domains.map(&:kinds) ]

      # @return [Array<Vocabulary>] those of its domains, and those its sources fill
      def known_vocabularies = domains.flat_map(&:vocabularies) + vocabularies

      # @param kinds [Array<String>]
      # @return [Boolean] whether its facets and vocabularies are for such documents: those of a plugin
      #   with sources are for theirs, those of any other and of the core for all
      def serves?(kinds) = sources.empty? || gem == "core" || self.kinds.intersect?(kinds)

      # @return [Array<Section>] its sections, and one for each source, with what the core adds
      def settings
        sections.reject { kinds.include?(it.name) } + sources.map { source_settings(it.about) }
      end

      # @param about [SourceInfo] of one of its sources
      # @return [Section]
      def source_settings(about) = Section.for_source(about, section(about.kind))

      # @param name [String]
      # @return [Section, nil] as the plugin defined it
      def section(name) = sections.find { it.name == name }

      # @return [Array<String>] the settings sections that are its own, twice when it defines one twice
      def section_names = sections.map(&:name).then { it + (kinds - it) }

      # @return [Section, nil] what its enrichers are handed: the one named after it, else its first
      def main_settings = settings.then { |all| all.find { it.name == name } || all.first }
    end
  end
end
