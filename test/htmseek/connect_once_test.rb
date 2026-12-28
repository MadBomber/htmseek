# frozen_string_literal: true

require_relative "test_helper"

class HtmseekConnectOnceTest < Minitest::Test
  # Opens slowly and without a lock, as HTM does
  class Opener
    attr_reader :opened

    def initialize = @opened = 0

    def establish_connection!(load_models: nil)
      return @db if @db

      sleep 0.05
      @opened += 1
      @db = Object.new
    end
  end

  def test_threads_that_come_together_get_the_same_connection
    opener = Opener.new.tap { it.singleton_class.prepend(Htmseek::ConnectOnce) }
    got    = Array.new(4) { Thread.new { opener.establish_connection!(load_models: true) } }.map(&:value)
    assert_equal [ 1, 1 ], [ opener.opened, got.uniq.size ]
  end

  def test_htm_has_it
    assert_includes HTM::SequelConfig.singleton_class.ancestors, Htmseek::ConnectOnce
  end
end
