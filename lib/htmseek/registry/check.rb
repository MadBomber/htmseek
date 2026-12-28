# frozen_string_literal: true

module Htmseek
  class Registry
    # Whether the plugins go together
    class Check
      # What may be registered once => what one plugin registers of it
      ONCE = {
        "plugin"           => ->(plugin) { [ plugin.name ] },
        "source kind"      => ->(plugin) { plugin.kinds },
        "enricher"         => ->(plugin) { plugin.enrichers.map { it.about.name } },
        "domain"           => ->(plugin) { plugin.domains.map(&:name) },
        "theme"            => ->(plugin) { plugin.themes.map(&:name) },
        "view"             => ->(plugin) { plugin.views.map(&:id) },
        "settings section" => ->(plugin) { plugin.section_names }
      }.freeze

      # Something that was registered, and the gem that did it
      Claim = Data.define(:thing, :gem) do
        # @return [String] of a facet
        def type = thing.type.to_s

        # @return [String, nil] of tables, when the other's could be mistaken for them
        def clash(other)
          theirs = other.thing
          "The table prefix #{thing.prefix.inspect} of #{gem} overlaps with #{theirs.prefix.inspect} of #{other.gem}" if thing.overlaps?(theirs)
        end
      end

      # @param plugins [Array<Plugin>]
      def initialize(plugins)
        @plugins = plugins
      end

      # @return [Array<String>] a sentence for each, naming the plugins
      def problems = twice + torn_facets + @plugins.flat_map { PluginCheck.new(it).problems } + overlapping_tables

      # @return [Array<String>] a sentence for each difference that does no harm
      def warnings = torn_vocabularies

      # @return [Array<String>] what is registered more than once
      def twice = ONCE.flat_map { |what, things| repeated(claims(&things)).map { "The #{what} #{it}" } }

      # @return [Array<String>] the facets that two plugins give different types
      def torn_facets
        by_key = claims(&:facets).group_by { it.thing.key }.reject { |_, same| same.uniq(&:type).one? }
        by_key.map { |key, claims| "The facet #{key.inspect} has two types: #{typed(claims)}" }
      end

      # Two plugins may bring the same vocabulary. Where they describe it otherwise,
      # a collection shows what its own bring, its domain first (see Ground).
      #
      # @return [Array<String>]
      def torn_vocabularies
        torn = claims(&:known_vocabularies).group_by { it.thing.name }.reject { |_, same| same.uniq(&:thing).one? }
        torn.map { |name, claims| "The vocabulary #{name.inspect} is described differently by #{claims.map(&:gem).uniq.join(" and ")}. Each collection shows it as its domain does, or else its first source." }
      end

      # @return [Array<String>]
      def overlapping_tables = claims(&:tables).combination(2).filter_map { |one, other| one.clash(other) }

      private

      # @yield [Plugin] the things it registers
      # @return [Array<Claim>]
      def claims(&things) = @plugins.flat_map { claim(it, things) }

      def claim(plugin, things) = things.call(plugin).map { Claim.new(thing: it, gem: plugin.gem) }

      def repeated(claims)
        same = claims.group_by(&:thing).reject { |_, claims| claims.one? }
        same.map { |thing, claims| "#{thing.inspect} is registered twice, by #{claims.map(&:gem).join(" and ")}" }
      end

      def typed(claims) = claims.map { "#{it.type} in #{it.gem}" }.join(", ")
    end
  end
end
