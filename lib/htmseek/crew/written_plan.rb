# frozen_string_literal: true

module Htmseek
  module Crew
    # A plan that the planner wrote down as text instead of handing it over with its tool: a line each for the
    # question, the searches, the names and the chart, in Markdown or as the tool's own JSON.
    class WrittenPlan
      # "- **Searches:**", "Searches:", "\"searches\": ["
      LABEL = /\A\W*(question|search|name|chart)[^:]{0,20}:\W*?[*_\s]*(.*)\z/i
      # A line of a list that goes on with what the label began: "  - words", "2. words"
      ENTRY = /\A\s*(?:[-*•]|\d+[.)]|["“])\s*(.*)\z/
      # "- **Approach:** ...", which is none of the plan's
      OTHER = /\A\W*\p{L}[\p{L} ]{0,30}:/
      # Words of a search or a name at most; the tool asks for six. More is a sentence about the plan.
      MOST  = 10

      # @param text [String] what the planner said
      # @return [Hash, nil] question:, searches:, names:, chart: as the plan tool takes them; nil when the text is no
      #   plan: it has to name searches, and to say whether a chart is wanted
      def self.read(text) = new(text).plan

      # @param text [String]
      def initialize(text)
        @parts = Hash.new { |parts, label| parts[label] = [] }
        text.to_s.each_line(chomp: true) { note(it) }
      end

      # @return [Hash, nil] see .read
      def plan
        searches = phrases("search")
        chart    = chart?
        { question: @parts["question"].first.to_s, searches:, names: phrases("name"), chart: } unless searches.empty? || chart.nil?
      end

      private

      def note(line)
        return if line.strip.empty?

        label, value = line.match(LABEL)&.captures
        @label = label ? label.downcase : (@label if line.match?(ENTRY) && !line.match?(OTHER))
        value ||= line[ENTRY, 1]
        @parts[@label] << value.strip if @label && !value.strip.empty?
      end

      # @return [Boolean, nil] nil when it does not say
      def chart?
        said = @parts["chart"].first.to_s[/\A\W*(true|yes|false|no)\b/i, 1] or return
        said.match?(/true|yes/i)
      end

      # @return [Array<String>]
      def phrases(label) = @parts[label].flat_map { split(it) }.select { it.match?(/\p{L}/) && !it.match?(/\Anone\z/i) && it.split.size <= MOST }

      # @return [Array<String>] what is between quotation marks, or else between commas
      def split(value)
        quoted = value.scan(/["“]([^"“”]+)["”]/).flatten
        (quoted.empty? ? value.split(/[,;]/) : quoted).map { it.gsub(/\A[\s*_\[]+|[\s*_\].]+\z/, "") }
      end
    end
  end
end
