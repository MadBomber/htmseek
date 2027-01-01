require "test_helper"

# H4: a reading fetches and stores twenty at a time, so what it has done stays done
class ReadingBatchesTest < ActiveSupport::TestCase
  # The worker is told to stop: no StandardError, so nothing in the application rescues it
  class Killed < Exception; end

  setup do
    @source = make_source
    @source.update(limit: 200)
  end

  # @param at [Integer, nil] at which of the documents that are asked for the error comes
  # @return [Array(Reading, Array<String>)] and the keys that were asked for
  # @param gone [Array<String>] keys that answer that they are not there
  def read(keys, at: nil, error: nil, stamp: "1", complete: true, gone: [])
    asked  = []
    reader = Object.new
    reader.define_singleton_method(:fetch) do |entry|
      asked << entry.key
      raise error if asked.size == at
      raise Htmseek::Gone, "It is not there" if gone.include?(entry.key)

      Htmseek::Document.new(title: entry.key, text: "#{stamp} #{entry.key}")
    end
    reading = @source.add_reading({}).tap(&:start)
    begin
      reading.take(Htmseek::Listing.new(entries: keys.map { Htmseek::Entry.new(key: it, stamp:) }, complete:), reader:)
    rescue Killed
      nil
    rescue Htmseek::Unavailable => e
      reading.fail_with(e.message, wait: e.wait)
    end
    [ reading.refresh, asked ]
  end

  def stored = @source.candidates.count

  def minutes_to_next = ((@source.refresh.next_read_at - Time.current) / 60).round

  def keys(count) = (1..count).map { format("k%03d", it) }

  # The made-up plugin may be read every five minutes, as a folder
  def often(&) = @source.plugin.about.then { |about| @source.plugin.stub(:about, about.with(shortest: 1/12r), &) }

  test "a source that is away at the 43rd of 45 keeps 40, loses none, and is tried again in 15 minutes" do
    freeze_time do
      reading, = often { read(keys(45), at: 43, error: Htmseek::Unavailable.new("It is down")) }
      assert_equal [ "failed", 40, 0, 40 ], [ reading.state, reading.added, reading.gone, stored ]
      assert_equal 15.minutes.from_now, @source.refresh.next_read_at
    end
    reading, asked = read(keys(45))
    assert_equal [ keys(45).last(5), 5, 45 ], [ asked, reading.added, stored ]
  end

  test "after it broke off again and again it is tried after 1 and 4 hours, then as any source that fails, and never later than its time" do
    freeze_time do
      waits = Array.new(4) do
        @source.update(next_read_at: 2.days.from_now)
        often { read(keys(45), at: 1, error: Htmseek::Unavailable.new("It is down")) }
        ((@source.refresh.next_read_at - Time.current) / 60).round
      end
      assert_equal [ 15, 60, 240, 24 * 60 ], waits

      @source.update(next_read_at: 5.minutes.from_now, failures: 0)
      often { read(keys(45), at: 1, error: Htmseek::Unavailable.new("It is down")) }
      assert_equal 5.minutes.from_now, @source.refresh.next_read_at
    end
  end

  test "one whose plugin wants hours between readings is tried sooner than that, but not within an hour" do
    freeze_time do
      waits = Array.new(3) do
        @source.update(next_read_at: 2.days.from_now)
        read(keys(45), at: 1, error: Htmseek::Unavailable.new("It is down"))
        minutes_to_next
      end
      assert_equal [ 60, 60, 240 ], waits, "the made-up plugin says 6 hours, as every plugin that says nothing"
    end
  end

  test "a source that says how long it wants to be left alone is not asked before, whatever would be sooner" do
    freeze_time do
      read(keys(45), at: 1, error: Htmseek::Unavailable.new("Too many requests", wait: 5.hours.to_i))
      assert_equal 5 * 60, minutes_to_next
      @source.update(next_read_at: 1.minute.from_now, failures: 0)
      often { read(keys(45), at: 1, error: Htmseek::Unavailable.new("Too many requests", wait: 60)) }
      assert_equal 1, minutes_to_next, "a shorter wait puts nothing off"
    end
  end

  test "a source that is paused, or asks whether documents are gone, stays so when a try comes early" do
    read(keys(12), stamp: nil)
    held, = read(keys(12), stamp: nil, gone: keys(8))
    @source.refresh.pause
    read(keys(20), at: 1, error: Htmseek::Unavailable.new("It is down"))

    travel(90.minutes) { assert_empty Source.due.where(id: @source.id) }
    assert_equal [ held.id, :paused ], [ @source.refresh.held_reading.id, @source.next_reading ]
    assert_equal 0, @source.listings_dataset.exclude(gone_at: nil).count
  end

  test "what was gone is asked for whatever the limit, and is not there again for being listed" do
    read(keys(6), stamp: nil)
    read(keys(6), stamp: nil, gone: %w[k006])
    assert_equal 1, @source.listings_dataset.exclude(gone_at: nil).count
    @source.update(own_settings: { relook_limit: 1 })

    asked = travel(2.days) { read(keys(6), stamp: nil, gone: %w[k006]).last }
    assert_equal %w[k001 k006], asked.sort
    assert_equal [ 1, %w[k006] ], [ @source.listings_dataset.exclude(gone_at: nil).count, @source.refusals_dataset.select_map(:key) ]
  end

  test "a question about what answered that it is gone does not empty itself behind the limit" do
    away = keys(8)
    read(keys(12), stamp: nil)
    held, = read(keys(12), stamp: nil, gone: away)
    assert_equal [ true, 8 ], [ held.held?, held.missing.count ]
    @source.update(own_settings: { relook_limit: 1 })

    asked = travel(3.hours) { read(keys(12), stamp: nil, gone: away).last }
    assert_empty away - asked
    assert_equal 8, @source.refresh.held_reading.missing.count
    assert_equal 0, @source.listings_dataset.exclude(gone_at: nil).count, "none was taken for gone"
  end

  test "what waits behind the limit keeps all that is written down about it" do
    read(keys(3), stamp: "1")
    before = @source.listings_dataset.order(:document_id).select_map(%i[stamp note asked_at gone_at])
    @source.update(own_settings: { relook_limit: 1 })
    reading, asked = travel(1.hour) { read(keys(3), stamp: nil) }

    assert_equal [ %w[k001], 3, 1 ], [ asked, reading.present, reading.changed ]
    assert_equal before.drop(1), @source.listings_dataset.order(:document_id).select_map(%i[stamp note asked_at gone_at]).drop(1)
  end

  test "a source that is down before it lists anything is not tried early" do
    freeze_time do
      @source.update(next_read_at: 2.days.from_now)
      @source.add_reading({}).tap(&:start).fail_with("It is down")
      assert_equal 2.days.from_now, @source.refresh.next_read_at
    end
  end

  test "what brings its document with the listing is compared whatever the limit, and so is all without one" do
    sorting = Htmseek::Reading::Sorting.new(%w[a b c d].map { Htmseek::Reading::Known.new(key: it) }, [], Time.current)
    entries = [ Htmseek::Entry.new(key: "a"), Htmseek::Entry.new(key: "b", document: Htmseek::Document.new(title: "B", text: "b")), Htmseek::Entry.new(key: "c"), Htmseek::Entry.new(key: "d", stamp: "1") ]
    assert_equal [ %w[a b d], %w[c] ], sorting.within(entries, 1).map { |part| part.map(&:key) }
    assert_equal [ entries, [] ], sorting.within(entries, nil)
  end

  test "nothing is lost by a reading that broke off, whatever was missing in it" do
    read(keys(30))
    reading, = read(keys(25), at: 22, error: Htmseek::Unavailable.new("It is down"), stamp: "2")
    assert_equal [ 0, 30 ], [ reading.gone, @source.listings_dataset.where(gone_at: nil).count ]
    assert_equal 20, reading.changed
  end

  test "a job that is killed in the second batch leaves the first one whole, and its numbers are written" do
    reading, = read(keys(45), at: 33, error: Killed)
    assert_equal [ "running", 20, 20 ], [ reading.state, reading.added, stored ]
    assert_equal 20, @source.listings_dataset.count
    assert_empty @source.candidates.exclude(id: Version.select(:document_id)), "no document without a text"

    Reading.release_interrupted
    assert_equal [ "failed", 20 ], reading.refresh.then { [ it.state, it.added ] }
    assert_equal [ keys(45).drop(20), 45 ], [ read(keys(45)).last, stored ]
  end

  test "a job that is killed while it stores leaves no part of a document" do
    count = 0
    whole = Document.method(:receive)
    dying = ->(*given) { (count += 1) == 25 ? raise(Killed) : whole.call(*given) }
    Document.stub(:receive, dying) { read(keys(45)) }

    assert_equal 0, @source.candidates.exclude(id: Version.select(:document_id)).count
    assert_equal stored, @source.listings_dataset.count, "each that is stored is listed"
    Reading.release_interrupted # as the restart does that follows: a reading that was given up writes nothing
    read(keys(45))
    assert_equal 45, stored
  end

  test "what was refused in the first batch is remembered though the second broke off" do
    skip_first = Object.new
    skip_first.define_singleton_method(:fetch) do |entry|
      raise Htmseek::Skip, "no text in it" if entry.key == "k001"
      raise Htmseek::Unavailable, "It is down" if entry.key == "k030"

      Htmseek::Document.new(title: entry.key, text: entry.key)
    end
    listing = Htmseek::Listing.new(entries: keys(45).map { Htmseek::Entry.new(key: it, stamp: "1") }, complete: true)
    assert_raises(Htmseek::Unavailable) { @source.add_reading({}).take(listing, reader: skip_first) }

    assert_equal %w[k001], @source.refusals_dataset.select_map(:key)
  end

  test "documents that have no stamp are looked at again oldest first, up to a limit of their own" do
    read(keys(6), stamp: nil)
    @source.update(own_settings: { relook_limit: 2 })
    rounds = Array.new(3) { |turn| travel((turn + 1).hours) { read(keys(6), stamp: nil).last } }
    assert_equal [ 2, 2, 2 ], rounds.map(&:size)
    assert_equal keys(6), rounds.flatten.sort
    assert_equal keys(6), read(keys(6), stamp: "2").last.sort, "another stamp is always looked at"
  end

  test "it is locked only while a batch is stored, never while the source is asked" do
    inside = false
    lock   = HTM.db.method(:transaction)
    HTM.db.stub(:transaction, ->(*given, **options, &work) { lock.call(*given, **options) { inside = true and work.call } .tap { inside = false } }) do
      reader = Object.new
      told   = []
      reader.define_singleton_method(:fetch) { |entry| told << inside and Htmseek::Document.new(title: entry.key, text: entry.key) }
      @source.add_reading({}).take(Htmseek::Listing.new(entries: keys(25).map { Htmseek::Entry.new(key: it) }, complete: true), reader:)
      assert_equal [ false ], told.uniq
    end
  end
end
