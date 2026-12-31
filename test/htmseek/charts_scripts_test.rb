# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# The charts of the Distributions tab, in the browser
class HtmseekChartsScriptsTest < Minitest::Test
  def test_the_scripts
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "charts_test.mjs"))

    assert_predicate status, :success?, output
  end
end
