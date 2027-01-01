# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# The views that the plugins of the application add to the page
class HtmseekExtensionsTest < Minitest::Test
  %w[extensions mounting state search results drawer ask old_addresses rail focus].each do |name|
    define_method("test_the_scripts_of_#{name}") do
      skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
      output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "#{name}_test.mjs"))

      assert_predicate status, :success?, output
    end
  end
end
