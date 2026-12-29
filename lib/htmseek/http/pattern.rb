# frozen_string_literal: true

require "strscan"

module Htmseek
  module Http
    # A path as robots.txt writes it: "*" is anything, "$" at the end is the end.
    # Looked for in one pass, without a regular expression: with many stars that could take hours
    #
    # parts - what is between the stars
    # whole - whether the last part must be the end
    class Pattern < Value.define(:parts, :whole)
      LONGEST = 2_000 # letters
      STARS   = 10

      # @param path [String]
      # @return [Pattern, nil] nil when it is too long, or has too many stars
      def self.of(path)
        parts = path.delete_suffix("$").split("*", -1)
        new(parts:, whole: path.end_with?("$")) if path.length <= LONGEST && parts.size <= STARS + 1
      end

      # @param path [String]
      # @return [Pattern] of its beginning alone, which fits more than all of it
      def self.beginning(path) = new(parts: [ path[/\A[^*]*/][0, LONGEST] ], whole: false)

      # @param path [String]
      # @return [Boolean] whether it begins with the first part, and the others come after it in their order
      def fits?(path)
        first, *others = parts
        last = others.pop if whole
        rest = StringScanner.new(path)
        return false unless rest.skip(first) && others.all? { rest.skip_until(it) }

        last ? rest.rest.end_with?(last) : !whole || rest.eos?
      end
    end
  end
end
