# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # A model that is kept from thinking sometimes does it aloud: "Let me write", "Pick 5."
    module Talk
      MUSING = /\A\W*(?:let\ me\b|let's\b|wait\b|okay\b|hmm|actually,|i(?:'ll|'m|\ will|\ need|\ should|\ must|\ can|\ have)\b|(?:first|next|opening)\ sentence|format\b|bullets?\b|
                  pick\ \d|no\ headings|question\b\W*:|the\ (?:question|user|answer|writer|instructions?)\b|(?:that's|that\ is|only)\ \d+\ bullets|also\W*\z|now\ (?:the|write))/ix
      # In front of a line of a list
      BULLET  = /\A\s*(?:[-*•]|\d+[.)])\s+/
      THOUGHT = %r{</?think>}i
      # An answer has no more sentences than this
      MOST    = 12

      module_function

      # @return [Boolean] whether +text+ is a model talking to itself, or going on without end
      def rambling?(text)
        said = text.lines.flat_map { Text.sentences(it.sub(BULLET, "")) }
        text.match?(THOUGHT) || said.size > MOST || said.any? { it.match?(MUSING) }
      end

      # @return [String] what is left when that is taken out: the last try, without the talk
      def sober(text)
        kept = text.split(THOUGHT).last.to_s.lines.map { without_talk(it) }.reject { it.match?(/\A\s*[-*•]?\s*\z/) }
        kept.uniq.first(6).join("\n").sub(/\n(?=[^\s\-*•])/, "\n\n")
      end

      # @param line [String]
      # @return [String] its sentences that are no talk, behind its bullet
      def without_talk(line)
        bullet = line[BULLET].to_s
        "#{bullet}#{Text.sentences(line.delete_prefix(bullet)).grep_v(MUSING).join(' ')}"
      end
    end
  end
end
