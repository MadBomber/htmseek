# frozen_string_literal: true

require "test_helper"

# What is searched is in the address, and no view lights anything up. The views
# from before that still do are listed with the step that takes them out: the
# list only gets shorter, and is empty after step 4.7.
class FocusTest < ActiveSupport::TestCase
  FILES = %w[public/js/**/*.js plugins/*/public/**/*.js].freeze

  # The focus of bus.js in any form, and what draws by it. element.focus() and :focus are of the browser
  NAMED = /
    import\s*\{[^}]*\bfocus\b[^}]*\} | \bstate\.focus\b | \bon\('focus' | \bemit\('focus' | [?&]focus=1 | \bexport\ function\ focus\b |
    \blighten\b | \blighting\.js
  /x

  # File => the step that owes it. Take the line out with the last use
  OWED = {
    "4.2" => %w[public/js/views/overview.js],
    "4.3" => %w[plugins/authors/public/plugins/authors/teams.js plugins/pubmed/public/plugins/pubmed/journals.js public/js/views/observatory.js] +
             %w[change entities extension extraction figure headings likeness map parts ring time].map { "public/js/observatory/#{it}.js" },
    "4.4" => %w[public/js/graph/labels.js public/js/graph/renderer.js public/js/views/graph.js],
    "4.5" => %w[public/js/ask/sheet.js],
    "4.6" => %w[plugins/authors/public/plugins/authors/people.js],
    "4.7" => %w[public/js/bus.js public/js/views/knowledge.js]
  }.freeze

  test "only the views that are still to go light anything up" do
    named = Dir.glob(FILES, base: Rails.root).select { NAMED.match?(Rails.root.join(it).read) }

    owed = OWED.values.flatten

    assert_empty named - owed, "These light something up and are not listed"
    assert_empty owed - named, "These are clean: take them off the list"
  end

  test "nothing about the search is kept in the browser" do
    assert_empty Dir.glob(FILES, base: Rails.root).select { Rails.root.join(it).read.include?("sessionStorage") }
  end
end
