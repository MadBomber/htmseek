require "test_helper"

class PipelineHelperTest < ActionView::TestCase
  Told = Struct.new(:left)

  test "the time left is said in words, and that it is not known while it is not" do
    assert_equal "All of it will take about 3 hours.", time_left(Told.new(649 * 16.0))
    assert_equal "How long all of it will take is not known yet.", time_left(Told.new(nil))
  end
end
