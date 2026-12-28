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

        # @return [String, nil] of vocabularies, when one is open and the tags of the other could be mistaken for its own
        def shares(other)
          theirs = other.thing
          mine, its = thing.prefix, theirs.prefix
          return unless (thing.open || theirs.open) && (TagPath.within?(mine, its) || TagPath.within?(its, mine))

          "The prefix #{mine.inspect} of the vocabulary #{thing.name.inspect} of #{gem} overlaps with #{its.inspect} of #{theirs.name.inspect} of #{other.gem}. One of them is open, so its tags could not be told apart"
        end
      end

      # @param plugins [Array<Plugin>]
      def initialize(plugins)
        @plugins = plugins
      end

      # @return [Array<String>] a sentence for each, naming the plugins
      def problems = twice + torn_facets + @plugins.flat_map { PluginCheck.new(it).problems } + overlapping_tables + shared_prefixes + long_prefixes + torn_open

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

      # The tags of an open vocabulary are known by their prefix alone, so no other may be within it, nor it within another
      #
      # @return [Array<String>]
      def shared_prefixes
        prefixed = claims(&:known_vocabularies).select { it.thing.prefix }.uniq { it.thing.name }
        prefixed.combination(2).filter_map { |one, other| one.shares(other) }
      end

      # Two descriptions of an open vocabulary would be two places for the same tags
      #
      # @return [Array<String>]
      def torn_open
        torn = claims(&:known_vocabularies).group_by { it.thing.name }.select { |_, same| same.any? { it.thing.open } && !same.uniq { it.thing.to_h.values_at(:prefix, :open) }.one? }
        torn.map { |name, same| "The open vocabulary #{name.inspect} has two prefixes, or is not open for all: #{same.map(&:gem).uniq.join(" and ")} differ" }
      end

      # @return [Array<String>]
      def long_prefixes
        long = claims(&:known_vocabularies).uniq(&:thing).select { it.thing.open && it.thing.prefix.to_s.size > TagPath::LEVEL }
        long.map { |claim| "The prefix of the open vocabulary #{claim.thing.name.inspect} of #{claim.gem} is longer than #{TagPath::LEVEL} characters" }
      end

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
