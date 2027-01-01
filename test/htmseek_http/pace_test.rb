# frozen_string_literal: true

require_relative "http_case"

class HttpPaceTest < Minitest::Test
  include HttpCase

  # @return [Array<Numeric>] what it would have waited
  def waits_of(*paces)
    [].tap { |waits| paces.each { |pace| pace.define_singleton_method(:sleep) { |seconds| waits << seconds } } }
  end

  # @yieldparam clock [Hash] :now is what Pace takes for the time
  def with_clock
    clock = { now: 1_000.0 }
    Pace.stub(:now, -> { clock[:now] }) { yield clock }
  end

  def ask(server, pause = 0) = Pace.new(server, pause).turn { nil }

  def servers = Pace::LINES.servers

  def test_a_line_is_forgotten_an_hour_after_its_last_answer
    with_clock do |clock|
      ask("a.example")
      clock[:now] += 3_600
      ask("b.example")
      assert_equal %w[a.example b.example], servers
      clock[:now] += 1
      ask("b.example")
      assert_equal %w[b.example], servers
    end
  end

  def test_a_line_is_not_forgotten_before_the_wait_in_it_is_over
    with_clock do |clock|
      ask("a.example", 7_200)
      clock[:now] += 7_000
      ask("b.example")
      slow = Pace.new("a.example", 7_200)
      waits = waits_of(slow)
      slow.turn { nil }

      assert_equal [ 200.0 ], waits
    end
  end

  def test_a_line_that_somebody_stands_in_is_not_forgotten
    with_clock do |clock|
      Pace.new("a.example", 0).turn do
        clock[:now] += 10_000
        ask("b.example")

        assert_includes servers, "a.example"
      end
    end
  end

  def test_who_kept_a_pace_for_long_stands_in_the_same_line_as_others
    with_clock do |clock|
      old = Pace.new("a.example", 5).tap { |pace| pace.turn { nil } }
      clock[:now] += 10_000
      ask("b.example")
      waits = waits_of(old)
      ask("a.example")
      old.turn { nil }

      assert_equal [ 5.0 ], waits
    end
  end

  def test_many_at_once_lose_no_line
    with_clock do |clock|
      at_once = Hash.new(0)
      most    = 0
      Array.new(8) do |n|
        Thread.new do
          50.times do |turn|
            name = "#{(n + turn) % 3}.example"
            Pace.new(name, 0).turn { most = [ most, at_once[name] += 1 ].max; clock[:now] += 2_000; Thread.pass; at_once[name] -= 1 }
          end
        end
      end.each(&:join)

      assert_equal 1, most
      assert_operator servers.size, :<=, 3
    end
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
