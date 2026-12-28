# frozen_string_literal: true

require "test_helper"
require "support/lights"

# What is searched is in the address, and no view lights anything up. The views
# from before that still do are listed with the step that takes them out: the
# list only gets shorter, and is empty after step 4.7. Those of the plugins are in
# test/plugins/focus_test.rb.
class FocusTest < ActiveSupport::TestCase
  include Lights

  # Step => the files that it owes. Take one out with the last use
  OWED = {
    "4.2" => %w[public/js/views/overview.js],
    "4.3" => %w[public/js/views/observatory.js] + %w[change entities extension extraction figure headings likeness map parts ring time].map { "public/js/observatory/#{it}.js" },
    "4.4" => %w[public/js/graph/labels.js public/js/graph/renderer.js public/js/views/graph.js],
    "4.5" => %w[public/js/ask/sheet.js],
    "4.7" => %w[public/js/bus.js public/js/views/knowledge.js]
  }.freeze

  test "only the views that are still to go light anything up" do
    assert_only_owed_lights("public/js/**/*.js", OWED)
  end

  test "nothing about the search is kept in the browser" do
    assert_empty Dir.glob(%w[public/js/**/*.js plugins/*/public/**/*.js], base: Rails.root).select { Rails.root.join(it).read.include?("sessionStorage") }
  end
end
