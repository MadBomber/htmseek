# frozen_string_literal: true

module Htmseek
  module Contracts
    # The names that a browser module exports. Not a parser of JavaScript: it
    # takes out comments, texts and patterns, and reads the export statements
    # that are left. Of "export const a = 1, b = 2" it sees only a.
    module Exports
      TEMPLATE = /(?<template>`(?:\\.|\$\{(?:\g<template>|\g<braces>|[^`{}])*\}|[^`\\])*`){0}(?<braces>\{(?:\g<template>|\g<braces>|[^`{}])*\}){0}\g<template>/m
      # A slash begins a pattern only where a value may stand, else it divides
      PATTERN  = %r{(?<=[(,=:\[!&|?\{\};>])\s*/(?![*/])(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^/\\\n\[])+/[a-z]*}
      LITERAL  = %r{//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|#{TEMPLATE}|#{PATTERN}}m

      SINGLE = /(?<![\w$.])export\s+(?:(?:async\s+)?function\b\s*\*?|class\b|const\b|let\b|var\b)\s*([\w$]+)/
      LIST   = /(?<![\w$.])export\s*\{([^}]*)\}/

      # @param source [String] the text of a module
      # @return [Array<String>] in the order of the kinds: single ones, then those of lists
      def self.of(source)
        code = source.gsub(LITERAL, " 0 ")
        code.scan(SINGLE).flatten + code.scan(LIST).flatten.flat_map { it.split(",") }.map { it.split(/\bas\b/).last.to_s.strip }.reject(&:empty?)
      end
    end
  end
end
