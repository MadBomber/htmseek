# frozen_string_literal: true

require "test_helper"
require "open3"

# public/js/tokens.js and theme.js, under node
class BrowserThemeTest < ActiveSupport::TestCase
  test "the scripts read the theme and change it" do
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "theme_test.mjs"))

    assert_predicate status, :success?, output
  end
end
