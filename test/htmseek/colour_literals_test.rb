# frozen_string_literal: true

require "test_helper"

# A theme gives every colour: none is written into a style sheet, a script or
# Ruby. They name a colour, var(--ink) or token("ink"). What still holds some is
# listed under OWED with the step that takes them out; the list only gets
# shorter, and the gate 2.8 wants it empty.
class ColourLiteralsTest < ActiveSupport::TestCase
  FILES = %w[
    public/css/**/*.css
    public/js/**/*.js
    lib/**/*.{rb,html}
    app/**/*.{rb,html.erb}
    plugins/**/*.{rb,js,css,erb,html}
  ].freeze

  # Where the colours are written: the themes themselves
  DEFINITIONS = %w[lib/htmseek/core/themes.rb].freeze

  # File => the step that owes it. Take the line out with the last literal.
  OWED = {
    "public/js/observatory/change.js" => "2.4",
    "public/js/observatory/figure.js" => "2.4",
    "public/js/observatory/map.js" => "2.4",
    "public/js/observatory/parts.js" => "2.4",
    "public/js/observatory/people.js" => "2.4",
    "public/js/observatory/ring.js" => "2.4",
    "lib/htmseek/graph/template.html" => "2.4",
    "public/js/components/karyogram.js" => "2.5",
    "public/js/memory/health.js" => "2.5",
    "public/js/memory/life.js" => "2.5",
    "public/js/views/knowledge.js" => "2.5",
    "public/js/views/overview.js" => "2.5",
    "lib/htmseek/crew/chart.rb" => "2.5"
  }.freeze

  NAMES = "white|black|red|green|blue|yellow|orange|purple|pink|brown|gray|grey|silver|gold|cyan|magenta|teal|navy"
  # A hex value, a colour function, a named colour as a value in a style sheet or
  # as a whole string elsewhere. transparent and currentColor are no colours.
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
    "public/css/tokens.css" => /\A\s*(?:--(?:shadow|shadow-deep|veil):)/,
    # the example in the message about a value that is no colour
    "lib/htmseek/plugin_api/theme.rb" => /not a colour such as/
  }.freeze

  # @return [Array<String>] the literals of a text, with their lines
  def self.literals(path, text)
    kinds = LITERAL.except(path.end_with?(".css") ? :named_in_script : :named_in_css)
    comment = path.end_with?(".rb") ? %r{^[ \t]*#.*} : %r{^[ \t]*//.*}
    code = text.gsub(%r{/\*.*?\*/}m) { "\n" * it.count("\n") }.gsub(comment, "")
    code.lines.each.with_index(1).filter_map do |line, number|
      "#{path}:#{number}: #{line.strip}" if kinds.values.any? { it.match?(line) } && !ALLOWED[path]&.match?(line)
    end
  end

  def literals_of(path) = self.class.literals(path, Rails.root.join(path).read)

  test "there is no colour outside the themes and what is owed" do
    paths = FILES.flat_map { Dir.glob(it, base: Rails.root) }
    assert_operator paths.size, :>, 100

    assert_empty (paths - DEFINITIONS - OWED.keys).flat_map { literals_of(it) }
  end

  test "what is owed is still owed" do
    paid = OWED.keys.reject { Rails.root.join(it).file? && literals_of(it).any? }

    assert_empty paid, "no literal is left in these: take them out of OWED"
  end

  test "what is a literal is noticed" do
    css = "a { color: #fff; }\nb { fill: rgb(0 0 0); }\nc { border: 1px solid white; }\n/* #000 */\nd { white-space: nowrap; color: transparent; }\n"
    js  = "x = '#338ced';\ny = 'red';\nz = `rgba(0,0,0,.5)`;\n// '#000'\nw = rgb(token('ink')); w = 'currentColor'; v = '#/graph'; u = 'token:ink';\n"
    rb  = "BLUE = \"#338ced\"\n# see #123\n\"token:ink\"\n"

    assert_equal [ 1, 2, 3 ], lines_of("a.css", css)
    assert_equal [ 1, 2, 3 ], lines_of("a.js", js)
    assert_equal [ 1 ], lines_of("a.rb", rb)
  end

  def lines_of(path, text) = self.class.literals(path, text).map { it.split(":")[1].to_i }
end
