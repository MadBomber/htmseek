# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# The tooltips that a large pointer does not cover: where they go, what the browser keeps, what they say
class HtmseekTipsScriptsTest < Minitest::Test
  def test_the_scripts
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "tips_test.mjs"))

    assert_predicate status, :success?, output
  end
end
