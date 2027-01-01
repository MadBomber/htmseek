# frozen_string_literal: true

module Htmseek
  class Registry
    # What is wrong in one plugin by itself, whatever else is installed
    class PluginCheck
      # Something that says what is wrong with it, but not who it is
      Named = Data.define(:what, :name, :wrong) do
        def self.of(what, thing) = new(what:, name: thing.name, wrong: thing.problems)

        def problems = wrong.map { "The #{what} #{name.inspect}: #{it}" }
      end

      # @param plugin [Plugin]
      def initialize(plugin)
        @plugin = plugin
        @abouts = plugin.sources.map(&:about)
      end

      # @return [Array<String>] a sentence for each, with the plugin
      def problems = (named + things + limits + reserved + astray).map { "#{it} (#{@plugin.gem})" }

      # @return [Array<String>] of sources, enrichers, domains, themes and vocabularies
      def named
        [ *@abouts.map { Named.of("source", it) }, *@plugin.enrichers.map { Named.of("enricher", it.about) },
          *@plugin.domains.map { Named.of("domain", it) }, *@plugin.themes.map { Named.of("theme", it) },
          *@plugin.known_vocabularies.uniq.map { Named.of("vocabulary", it) } ].flat_map(&:problems)
      end

      # @return [Array<String>] of facets, views, tables and settings
      def things = [ *@plugin.facets, *@plugin.views, *@plugin.tables ].flat_map(&:problems) + @plugin.settings.flat_map(&:repeats)

      # @return [Array<String>] the limits that are not among the settings
      def limits = @abouts.flat_map { it.limit_problems(@plugin.source_settings(it)) }

      # @return [Array<String>] one sentence when it serves files at addresses that are the core's or another plugin's
      def astray
        files = Plugin.astray(@plugin.assets, @plugin.name)
        return [] if files.empty?

        [ "It serves #{files.first(3).map { "/#{it}" }.join(", ")}#{" and #{files.size - 3} more" if files.size > 3}: a plugin's files belong below /plugins/#{@plugin.name}/" ]
      end

      # @return [Array<String>] the table prefixes that only the core may have
      def reserved
        return [] if @plugin.gem == "core"

        @plugin.tables.select(&:reserved?).map { "The table prefix #{it.prefix.inspect} begins with #{Tables::RESERVED}, which is reserved for the core" }
      end
    end
  end
end
