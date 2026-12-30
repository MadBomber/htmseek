# frozen_string_literal: true

require_relative "test_helper"

# The core knows nothing of PubMed, nor of medicine: what belongs to a source or
# a field comes from its plugin. Comments may give an example.
class CoreWordsTest < Minitest::Test
  FILES = %w[app/**/*.{rb,erb,js} lib/**/*.{rb,rake} config/**/*.{rb,yml} public/js/**/*.js public/css/**/*.css
             lib/htmseek/graph/template.html].freeze
  WORDS = /pubmed|mesh|journal|pmid|abstract|ncbi|medic|karyo|\bgenes?\b|chromosom|affiliation|disease|\bdrugs?\b|patient|clinical|syndrome|authors\.|\btrials?\b/i
  # What removes the comments of each kind of file. A # inside of a line may be more than a comment, so it needs a space on both sides.
  COMMENTS = { ".html" => %r{<!--.*?-->|/\*.*?\*/|(?<![:'"`\\])//[^\n]*}m, ".css" => %r{/\*.*?\*/}m, ".js" => %r{/\*.*?\*/|(?<![:'"`\\])//[^\n]*}m, ".erb" => /<%#.*?%>/m }.freeze
  HASH     = /^\s*#.*$|\s#\s.*$/

  # Lines that may have one: the file, and what the line says
  FINE = {
    "app/models/application_record.rb" => /primary_abstract_class/, # Rails' own
    "lib/htmseek/crew/citations.rb"    => /abstracts\?/,            # a word that a writer may use for its sources
    "lib/htmseek/crew/citing.rb"       => /POINTS = /,             # words that tie a claim to another, and what the writer is told of them
    "lib/htmseek/crew/members.rb"      => /Never write "that trial"/,
    # The text of a document is called so until the recordings are made anew (2.8b)
    "lib/htmseek/dataset/records.rb"   => /:abstract/,
    "lib/htmseek/dataset/index.rb"     => /abstract: row\.body/,
    "lib/htmseek/reader.rb"            => /:?abstract/,
    "lib/htmseek/crew/evidence.rb"     => /article\.abstract/,
    "lib/htmseek/crew/mentions.rb"     => /article\.abstract/,
    "public/js/drawer/article.js"      => /it\.abstract/,
    "public/js/graph/picture.js"       => /three\.Mesh/,          # three.js's own names for what a point is made of
    "public/js/drawer/versions.js"     => /abstract/,
    "public/css/drawer.css"            => /\.abstract/
  }.freeze

  # @return [Array<String>] "file:line: what it says" of each line with such a word
  def self.found(path, text)
    code = text.gsub(COMMENTS.fetch(File.extname(path), HASH)) { "\n" * it.count("\n") }
    code.lines.each.with_index(1).filter_map { |line, number| "#{path}:#{number}: #{line.strip}" if line.match?(WORDS) && !FINE[path]&.match?(line) }
  end

  def test_no_word_of_a_plugin_is_in_the_core
    paths = Dir.glob(FILES, base: Rails.root)

    assert_operator paths.size, :>, 200
    assert_empty paths.flat_map { self.class.found(it, Rails.root.join(it).read) }
  end

  def test_what_may_have_one_still_does
    assert_empty FINE.reject { |path, line| Rails.root.join(path).file? && Rails.root.join(path).read.match?(line) }.keys
  end

  def test_a_word_is_found_and_a_comment_is_not
    assert_equal [ "a.js:2: say('Journals');" ], self.class.found("a.js", "// a journal\nsay('Journals');\n/* mesh\n mesh */")
    assert_equal [ 'a.rb:2: "#{pmid}"' ], self.class.found("a.rb", "# PubMed\n\"\#{pmid}\" # MeSH\n")
  end
end
