require "test_helper"

class WorkersTest < ActiveSupport::TestCase
  test "it is the number that is said, and the default when nothing is" do
    assert_equal [ 1, 6, 12 ], [ "1", " 6 ", "12" ].map { Workers.count({ Workers::SETTING => it }) }
    assert_equal [ Workers::DEFAULT ] * 3, [ {}, { Workers::SETTING => "" }, { "PARALLEL_WORKERS" => "9" } ].map { Workers.count(it) }
  end

  test "what is no number of processes ends the run and says what the setting is" do
    %w[0 -2 many 2.5 0x4].each do |odd|
      message = assert_raises(Workers::Unclear) { Workers.count({ Workers::SETTING => odd }) }.message
      assert_equal "HTMSEEK_TEST_WORKERS is the number of processes that run the tests, 1 or more, not #{odd.inspect}. No test was run.", message
    end
  end

  test "what one worker did is run again in one process" do
    assert_equal 1, Workers.count({ Replay::SETTING => "some.txt", Workers::SETTING => "6" })
    assert_equal 6, Workers.count({ Replay::SETTING => " ", Workers::SETTING => "6" })
  end

  test "this run has as many as it says, and Rails' own setting is out of the way" do
    assert_equal Workers.count, Minitest.parallel_executor.size
    assert_nil ENV["PARALLEL_WORKERS"]
  end
end
