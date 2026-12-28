# frozen_string_literal: true

require "test_helper"

# A theme gives every colour: none is written into the style sheets and scripts
# that step 2.7 looks after. They name a colour, var(--ink) or token("ink").
class ColourLiteralsTest < ActiveSupport::TestCase
  FILES = %w[
    public/css/*.css
    public/js/{api,bus,charts,main,theme,tokens,ui}.js
    public/js/graph/*.js
    public/js/components/{drawer,palette}.js
    public/js/views/{graph,memory}.js
    lib/htmseek/crew/vega.rb
    app/controllers/themes_controller.rb
    app/views/shared/*.erb
  ].freeze

  NAMES = "white|black|red|green|blue|yellow|orange|purple|pink|brown|gray|grey|silver|gold|cyan|magenta|teal|navy"
  # A hex value, a colour function, a named colour as a value in a style sheet or
  # as a whole string in a script. transparent and currentColor are no colours.
  LITERAL = {
    hex: /#(?:\h{8}|\h{6}|\h{3,4})\b/,
    # with numbers in it: rgb(hex) is a function of ours, not a colour
    function: /\b(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch)\(\s*(?:[\d.]|\$\{)/,
    named_in_css: /:[^;{}]*(?<![-\w.])(?:#{NAMES})(?![-\w(])/,
    named_in_script: /(["'`])(?:#{NAMES})\1/i
  }.freeze

  # A line that may have one, and why
  ALLOWED = {
    # a shadow, and what is behind a dialog, is black in every theme
    "public/css/tokens.css" => /\A\s*(?:--(?:shadow|shadow-deep|veil):)/
  }.freeze

  # @return [Array<String>] the literals of a text, with their lines
  def self.literals(path, text)
    kinds = LITERAL.except(path.end_with?(".css") ? :named_in_script : :named_in_css)
    code = text.gsub(%r{/\*.*?\*/}m) { "\n" * it.count("\n") }.gsub(%r{^[ \t]*//.*}, "")
    code.lines.each.with_index(1).filter_map do |line, number|
      "#{path}:#{number}: #{line.strip}" if kinds.values.any? { it.match?(line) } && !ALLOWED[path]&.match?(line)
    end
  end

  test "there is no colour in them" do
    paths = FILES.flat_map { Dir.glob(it, base: Rails.root) }
    assert_operator paths.size, :>, 25

    assert_empty paths.flat_map { self.class.literals(it, Rails.root.join(it).read) }
  end

  test "what is a literal is noticed" do
    css = "a { color: #fff; }\nb { fill: rgb(0 0 0); }\nc { border: 1px solid white; }\n/* #000 */\nd { white-space: nowrap; color: transparent; }\n"
    js  = "x = '#338ced';\ny = 'red';\nz = `rgba(0,0,0,.5)`;\n// '#000'\nw = rgb(token('ink')); w = 'currentColor'; v = '#/graph'; u = 'token:ink';\n"

    assert_equal [ 1, 2, 3 ], lines_of("a.css", css)
    assert_equal [ 1, 2, 3 ], lines_of("a.js", js)
  end

  def lines_of(path, text) = self.class.literals(path, text).map { it.split(":")[1].to_i }
end
