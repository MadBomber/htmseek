# frozen_string_literal: true

module Htmseek
  # A text that is written in Markdown (SourceInfo#format), where it is shown as one line of
  # letters: the signs go, the words stay. The drawer draws such a text itself, public/js/markdown.js.
  module Markdown
    # Passages have these around what was found (ResultSet::Hits::Passages). They are kept
    KEPT = "\u{E000}\u{E001}"

    LINK     = /!?\[([^\]\n]*)\]\(((?:[^()\n]|\([^()\n]*\))*)\)/
    HEADING  = /^([ \t…#{KEPT}]*)\#{1,6}[ \t]+(?=\S)/ # at the start of a line only: "issue # 5" has none
    QUOTED   = /^([ \t#{KEPT}]*)(?:>[ \t]?)+/
    FENCE    = /^[ \t]*(?:`{3,}|~{3,})[^\n`]*$/
    STRONG   = /(\*\*|__)(?=\S)(.+?)(?<=\S)\1/m
    EMPHASIS = /(?<![\w*])([*_])(?=[^\s*_])(.+?)(?<=[^\s*_])\1(?![\w*])/
    CODE     = /`([^`\n]+)`/

    module_function

    # @param kind [String] of a source
    # @return [Boolean] whether its texts are written in Markdown; false when its plugin is gone
    def written?(kind, registry = Htmseek.registry) = registry.source(kind)&.about&.format == :markdown

    # @param text [String]
    # @return [String] without the signs of headings, quotations, emphasis, code and links. Of a link its words stay
    def plain(text)
      text.gsub(LINK) { "#{$1}#{$2.delete("^#{KEPT}")}" }
          .gsub(FENCE, "").gsub(QUOTED, '\1').gsub(HEADING, '\1')
          .gsub(STRONG, '\2').gsub(EMPHASIS, '\2').gsub(CODE, '\1')
    end
  end
end
