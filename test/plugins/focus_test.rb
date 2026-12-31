# frozen_string_literal: true

require "test_helper"
require "support/lights"
require "support/plugin_code"

# The plugins' part of test/htmseek/focus_test.rb
class PluginsFocusTest < ActiveSupport::TestCase
  include Lights

  OWED = {}.freeze

  test "only the views that are still to go light anything up" do
    scripts = PluginCode.files("public/**/*.js")

    assert_operator scripts.size, :>=, 3, "the scripts of the plugins that are gems are read too"
    assert_only_owed(scripts.select { |_, file| lights?(file.read) }.keys, OWED)
  end
end
