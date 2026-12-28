# frozen_string_literal: true

module Htmseek
  class Query
    # Reads a query from an address. What the grammar does not know is an error,
    # and not left out: the page would show more than the link promised.
    class Reading
      LONGEST       = 4_000 # bytes
      LONGEST_WORDS = 300   # characters

      # White space as the browser and Unicode know it, together
      SPACE = /[[:space:]\u{FEFF}]+/
      YEARS = /\A(?:(?<only>[1-9]\d{0,3})|(?<from>[1-9]\d{0,3})?-(?<to>[1-9]\d{0,3})?)\z/

      # The names in the address, what they are here, and what makes them of the text
      FIELDS = {
        "q" => [ :words, ->(text) {
          words = text.gsub(SPACE, " ").strip
          raise Malformed, "Search for at most #{LONGEST_WORDS} characters." if words.length > LONGEST_WORDS

          words unless words.empty?
        } ],
        "y" => [ :years, ->(text) { years(text) || raise(Malformed, "The years \"#{text[0, 20]}\" cannot be read.") } ],
        "m" => [ :meaning, ->(text) { text == "1" || raise(Malformed, "\"m\" can only be 1.") } ],
        "s" => [ :sort, ->(text) {
          %w[newest oldest].include?(text) ? text.to_sym : raise(Malformed, "Results can be sorted by newest or oldest.")
        } ],
        "p" => [ :page, ->(text) { text[/\A[1-9]\d{0,5}\z/]&.to_i || raise(Malformed, "There is no page \"#{text[0, 20]}\".") } ]
      }.freeze

      # All names that a query has in an address
      NAMES = [ "f", *FIELDS.keys ].freeze

      # @param text [String] "2005-2010", "2005-", "-2010" or "2005"
      # @return [Range<Integer>, nil] nil when it says no years
      def self.years(text)
        only, first, last = YEARS.match(text)&.values_at(:only, :from, :to)&.map { it&.to_i }
        return only..only if only

        first..last if (first || last) && (first || 0) <= (last || first)
      end

      # @param years [Range<Integer>, nil]
      # @return [String, nil] as in the address
      def self.written(years)
        first, last = years&.begin, years&.end
        return unless first || last

        first == last ? first.to_s : "#{first}-#{last}"
      end

      # @param text [String] escaped
      # @return [String]
      # @raise [ArgumentError] a % without its two digits, or not UTF-8
      def self.plain(text)
        URI.decode_www_form_component(text).tap { raise ArgumentError, "not UTF-8" unless it.valid_encoding? }
      end

      # @param address [String]
      # @return [String] without what is not of a query, such as of= and like=. What has no readable name stays, and is refused
      def self.own(address) = address.split("&").select { ours?(it[/\A[^=]*/]) }.join("&")

      # @param name [String] escaped
      # @return [Boolean]
      def self.ours?(name)
        name = plain(name)
        NAMES.include?(name) || name.include?("\0")
      rescue ArgumentError
        true
      end

      # @param string [String]
      def initialize(string)
        @string = string.to_s.dup.force_encoding(Encoding::UTF_8)
      end

      # @return [Query]
      # @raise [Malformed]
      def query
        raise Malformed, "This address is too long." if @string.bytesize > LONGEST

        Query.new(filters: Query.together(given.fetch("f", []).map { Filter.read(it) }), **fields)
      end

      # @return [Hash{String => Array<String>}] name => its values, unescaped
      # @raise [Malformed]
      def given
        @given ||= pairs.map { |pair| pair.map { Reading.plain(it) } }.group_by(&:first).transform_values { |all| all.map { it[1].to_s } }
      rescue ArgumentError
        raise Malformed, "This address is not written correctly."
      end

      private

      # @return [Array<Array<String>>] name and value, as they stand there
      def pairs
        raise Malformed, "This address has characters that cannot be read." if @string.match?(/%00|\0/)

        @string.split("&").map { it.split("=", 2) }
      end

      # @return [Hash] of the fields that are given; an empty one is not
      def fields
        FIELDS.to_h do |name, (field, read)|
          text, *more = given.fetch(name, [])
          raise Malformed, "This address has \"#{name}\" more than once." if more.any?

          [ field, (read.call(text) unless text.to_s.empty?) ]
        end.compact
      end
    end
  end
end
