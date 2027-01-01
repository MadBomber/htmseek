# frozen_string_literal: true

module Htmseek
  class Registry
    # All that the plugins bring, and each thing by its name
    module Catalogue
      # @param name [String] its short name: "pubmed"
      # @return [Plugin, nil] nil when it is not installed
      def plugin(name) = plugins.find { it.name == name }

      # @param name [String] of a plugin
      # @return [Array<String>] the names of all it does not work without: what it needs, then what those need, each once
      def needs_of(name)
        found = [ name ]
        found.each { |one| found.concat(plugin(one)&.needs.to_a - found) }
        found.drop(1)
      end

      # @return [Array<Class>]
      def sources = plugins.partition { it.gem != "core" }.flatten.flat_map(&:sources) # the form for a new one opens with the first

      # @param kind [String]
      # @return [Class, nil] nil when it is not installed
      def source(kind) = sources.find { it.about.kind == kind }

      # @return [Array<Class>]
      def enrichers = plugins.flat_map(&:enrichers)

      # @param enricher [Class]
      # @return [Section, nil] the settings it is handed, those of its plugin; nil when that has none.
      #   Their values: Settings.section(name, source:)
      def settings_of(enricher) = plugins.find { it.enrichers.include?(enricher) }&.main_settings

      # @return [Array<Vocabulary>] those of every domain and of every source, each name once
      def vocabularies = plugins.flat_map(&:known_vocabularies).uniq(&:name)

      # @return [Array<Domain>]
      def domains = plugins.flat_map(&:domains)

      # @param name [String]
      # @return [Domain, nil]
      def domain(name) = domains.find { it.name == name }

      # @return [Array<Theme>]
      def themes = plugins.flat_map(&:themes)

      # @param name [String]
      # @return [Theme, nil]
      def theme(name) = themes.find { it.name == name }

      # @return [Array<Extension>]
      def extensions = plugins.flat_map(&:extensions)

      # @param name [String]
      # @return [Boolean]
      def extension?(name) = extensions.any? { it.name == name }

      # @return [Array<Section>] by group and title. Every kind of source has one, with when_changed and when_deleted.
      def settings = plugins.flat_map(&:settings).sort_by { [ Section::GROUPS.index(it.group), it.title ] }
    end
  end
end
