require "test_helper"
require "timeout"

# Several readings at the same time, each in a thread of its own as in the queue
class ReadingSideBySideTest < ActiveSupport::TestCase
  self.takes_back = false
  self.use_transactional_tests = false

  teardown do
    MemoryFixture.new.load!(replace: true)
    Htmseek::Memory.reset!
  end

  # Waits in fetch until as many readings are there, so that they really go on at once
  class Meeting
    def initialize(count)
      @count = count
      @here  = Queue.new
      @all   = Queue.new
    end

    def wait
      @here << true
      @count.times { @all << true } if @here.size == @count
      @all.pop
    end
  end

  # @param keys [Array<String>]
  # @return [Object] a reader that has a text for each key but those that begin with "bad"
  def reader(keys, meeting, text)
    met = false
    Object.new.tap do |one|
      one.define_singleton_method(:list) { Htmseek::Listing.new(entries: keys.map { Htmseek::Entry.new(key: it, stamp: text) }, complete: true) }
      one.define_singleton_method(:fetch) do |entry|
        met ||= meeting.wait
        raise Htmseek::Skip, "no text in it" if entry.key.start_with?("bad")

        Htmseek::Document.new(title: entry.key, text: "#{text} of #{entry.key}")
      end
    end
  end

  # @param keys [Hash{Source => Array<String>}]
  # @return [Array<Reading>]
  def read_at_once(keys, text)
    meeting = Meeting.new(keys.size)
    threads = keys.map do |source, own|
      Thread.new do
        one = reader(own, meeting, text)
        source.add_reading({}).tap(&:start).take(one.list, reader: one)
      end
    end
    Timeout.timeout(60) { threads.map(&:value) }
  end

  test "two sources of one collection, and one of another, with the same keys" do
    home, away = make_collection, make_collection
    one, two   = %w[a b].map { make_source(it, collection: home) }
    other      = make_source("a", collection: away)
    [ one, two, other ].each { it.update(limit: 200) }
    shared, bad = (1..60).map { "k#{it}" }, (1..20).map { "bad#{it}" }

    [ "First", "Second" ].each { |text| read_at_once({ one => shared + bad, two => shared.reverse + bad, other => shared + bad }, text).each { assert_equal [ "finished", 80, 0, 20 ], [ it.state, it.found, it.failed, it.skipped ], it.error } }

    assert_equal [ 60, 60 ], [ home, away ].map { it.documents_dataset.count }
    assert_equal [ 60, 60, 60 ], [ one, two, other ].map { it.listings_dataset.where(gone_at: nil).count }
    assert_equal [ 20, 20, 20 ], [ one, two, other ].map { it.refusals_dataset.count }
  end
end
