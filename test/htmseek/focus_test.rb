# frozen_string_literal: true

require "test_helper"
require "support/lights"
require "support/plugin_code"

# What is searched is in the address, and no view lights anything up. The views
# from before that still do are listed with the step that takes them out: the
# list only gets shorter, and is empty after step 4.7. Those of the plugins are in
# test/plugins/focus_test.rb.
class FocusTest < ActiveSupport::TestCase
  include Lights

  # Step => the files that it owes. Take one out with the last use
  OWED = {}.freeze

  test "only the views that are still to go light anything up" do
    assert_only_owed_lights("public/js/**/*.js", OWED)
  end

  test "nothing about the search is kept in the browser" do
    assert_empty Dir.glob("public/js/**/*.js", base: Rails.root).select { Rails.root.join(it).read.include?("sessionStorage") }
    assert_empty PluginCode.files("public/**/*.js").select { |_, file| file.read.include?("sessionStorage") }.keys, "a plugin's script, also of one that is a gem"
  end
end
