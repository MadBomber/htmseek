# frozen_string_literal: true

require "test_helper"
require "support/lights"

# The plugins' part of test/htmseek/focus_test.rb
class PluginsFocusTest < ActiveSupport::TestCase
  include Lights

  OWED = {
    "4.3" => %w[plugins/authors/public/plugins/authors/teams.js plugins/pubmed/public/plugins/pubmed/journals.js],
    "4.6" => %w[plugins/authors/public/plugins/authors/people.js]
  }.freeze

  test "only the views that are still to go light anything up" do
    assert_only_owed_lights("plugins/*/public/**/*.js", OWED)
  end
end
