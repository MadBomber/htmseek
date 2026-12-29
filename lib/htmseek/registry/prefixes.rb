# frozen_string_literal: true

module Htmseek
  class Registry
    # Whether each tag below a prefix has one vocabulary. The tags of an open one are known by their prefix alone
    class Prefixes
      # @param claims [Array<Claim>] of the vocabularies of all plugins
      def initialize(claims)
        @claims = claims
      end

      # @return [Array<String>] a sentence for each, naming the plugins
      def problems = shared + long + torn

      # No other may be within the prefix of an open one, nor it within another
      #
      # @return [Array<String>]
      def shared = @claims.select(&:prefix).uniq(&:name).combination(2).filter_map { |one, other| one.shares(other) }

      # Two descriptions of an open vocabulary would be two places for the same tags
      #
      # @return [Array<String>]
      def torn
        open = @claims.select(&:open?).map(&:name)
        torn = @claims.group_by(&:name).slice(*open).reject { |_, same| same.uniq(&:placing).one? }
        torn.map { |name, same| "The open vocabulary #{name.inspect} has two prefixes, or is not open for all: #{same.map(&:gem).uniq.join(" and ")} differ" }
      end

      # @return [Array<String>]
      def long
        long = @claims.uniq(&:thing).select { it.open? && it.prefix.to_s.size > TagPath::LEVEL }
        long.map { "The prefix of the open vocabulary #{it.name.inspect} of #{it.gem} is longer than #{TagPath::LEVEL} characters" }
      end
    end
  end
end
