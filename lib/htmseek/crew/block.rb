# frozen_string_literal: true

module Htmseek
  module Crew
    # A paragraph (p), a line of a list (li) or a heading (h)
    Block = Data.define(:type, :claims) do
      # @param line [String]
      # @return [Array(String, String)] type, and text without what marks it
      def self.typed(line)
        case line
        when /\A(?:[-*•]|\d+[.)])\s+(.+)/ then [ "li", $1 ]
        when /\A\#{1,6}\s+(.+)/           then [ "h", $1 ]
        else [ "p", line ]
        end
      end

      # @param text [String] Markdown
      # @return [Array<Array(String, String)>] type and text of each block; lines of one paragraph are joined
      def self.split(text)
        text.split(/\n\s*\n/).flat_map { joined(it.lines.map(&:strip).reject(&:empty?).map { |line| typed(line) }) }
      end

      # @param lines [Array<Array(String, String)>] type and text
      # @return [Array<Array(String, String)>] with the lines of a paragraph as one
      def self.joined(lines)
        lines.chunk_while { |*both| both.map(&:first).uniq == [ "p" ] }.map { |same| [ same.first.first, same.map(&:last).join(" ") ] }
      end

      def empty? = claims.empty?
      # @yieldparam claim [Claim]
      # @yieldreturn [Claim, nil] what takes its place; nil: nothing
      def change(&) = with(claims: claims.filter_map(&))
    end
  end
end
