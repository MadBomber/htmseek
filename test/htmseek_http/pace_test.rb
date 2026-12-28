# frozen_string_literal: true

require_relative "http_case"

class HttpPaceTest < Minitest::Test
  include HttpCase

  # @return [Array<Numeric>] what it would have waited
  def waits_of(*paces)
    [].tap { |waits| paces.each { |pace| pace.define_singleton_method(:sleep) { |seconds| waits << seconds } } }
  end

  def test_it_waits_between_requests_and_not_before_the_first
    serve("/a", "hello")
    slow  = client(pause: 5)
    waits = waits_of(slow.pace(A))
    3.times { slow.get(A, want) }

    assert_equal 2, waits.size
    waits.each { assert_in_delta 5, it, 0.5 }
  end

  def test_it_waits_across_a_redirect_too
    serve("/a", status: 301, headers: { "Location" => "/b" })
    serve("/b", "there")
    slow  = client(pause: 5)
    waits = waits_of(slow.pace(A))
    slow.get(A, want)

    assert_equal 1, waits.size
  end

  def test_two_clients_of_one_server_wait_for_each_other_and_not_for_another_server
    one, same, other = %w[a.example a.example b.example].map { Pace.new(it, 5) }
    waits = waits_of(one, same, other)
    [ one, other ].each { |pace| pace.turn { nil } }
    assert_empty waits
    same.turn { nil }

    assert_in_delta 5, waits.first, 0.5
  end

  def test_one_server_is_asked_one_thing_at_a_time
    at_once = 0
    most    = 0
    threads = Array.new(4) do
      Thread.new do
        Pace.new("a.example", 0).turn { most = [ most, at_once += 1 ].max; sleep(0.01); at_once -= 1 }
      end
    end
    threads.each(&:join)

    assert_equal 1, most
  end

  def test_a_turn_that_failed_counts_and_lets_the_next_one_ask
    pace  = Pace.new("a.example", 5)
    waits = waits_of(pace)
    assert_raises(Trouble) { pace.turn { raise Trouble } }

    assert_equal :next, pace.turn { :next }
    assert_equal 1, waits.size
  end
end
