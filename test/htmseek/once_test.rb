# frozen_string_literal: true

require_relative "test_helper"

# What is worked out once, by several threads
class HtmseekOnceTest < Minitest::Test
  # @yield while something slow is being worked out
  def while_slow(keeper)
    begun, go_on = Queue.new, Queue.new
    slow = Thread.new { keeper.keep(:slow) { (begun << true) && go_on.pop } }
    begun.pop
    Timeout.timeout(2) { yield }
  ensure
    go_on << :done
    assert_equal :done, slow.value
  end

  def test_a_slow_one_does_not_hold_up_another
    once = Htmseek::Once.new

    while_slow(once) { assert_equal 1, once.keep(:quick) { 1 } }
  end

  def test_a_slow_one_is_worked_out_once_also_for_who_waits
    once, times = Htmseek::Once.new, 0
    work = -> { once.keep(:a) { sleep(0.02) && (times += 1) } }

    assert_equal [ 1 ] * 4, Array.new(4) { Thread.new(&work) }.map(&:value)
  end

  def test_no_and_nothing_are_kept_as_well
    once = Htmseek::Once.new

    assert_equal [ false, false ], [ once.keep(:no) { false }, once.keep(:no) { true } ]
  end

  def test_what_the_searches_ask_of_a_dataset_does_not_wait_for_the_map
    data = HtmseekTestRows.dataset

    while_slow(data) { assert_equal [ false, 1 ], [ data.pieces?, data.kinds.size ] }
  end
end
