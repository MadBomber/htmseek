require "test_helper"

# H3: what a source is told of what it has listed before, and what it writes down about it
class ReadingKnownTest < ActiveSupport::TestCase
  setup { @source = make_source }

  # Reads a source whose fetch is a block; it is told what is known, as a real one is
  def read(entries, complete: true, &fetch)
    source = Source[@source.id]
    reader = Object.new.tap { |one| one.define_singleton_method(:fetch) { |entry| fetch.call(entry, source.attached.known) } }
    source.add_reading({}).take(Htmseek::Listing.new(entries:, complete:), reader:).refresh
  end

  def entry(key, **) = Htmseek::Entry.new(key:, **)

  def text(words, **) = Htmseek::Document.new(title: "Page", text: words, **)

  def known = Source[@source.id].attached.known

  def versions = @source.candidates.first(key: "page").versions_dataset.count

  test "nothing is known at the first reading, and it is told in a hash that nobody can change" do
    assert_equal({}, known)
    assert_predicate known, :frozen?
  end

  test "a note of a document comes back with the stamp and the time of asking" do
    freeze_time do
      read([ entry("page", stamp: "1") ]) { text("A text.", note: { "etag" => "x" }) }
      assert_equal Htmseek::KnownEntry.new(stamp: "1", note: { "etag" => "x" }, asked_at: Time.current, gone: false), known["page"]
    end
  end

  test "a note of an entry is kept though nothing was fetched, and that of the document comes before it" do
    read([ entry("page", stamp: "1", note: "listed") ]) { text("A text.", note: "fetched") }
    assert_equal "fetched", known["page"].note
    read([ entry("page", stamp: "1", note: "listed again") ]) { flunk "its stamp is the same" }
    assert_equal "listed again", known["page"].note
    read([ entry("page", stamp: "1") ]) { flunk "its stamp is the same" }
    assert_equal "listed again", known["page"].note, "no note says nothing about the old one"
  end

  test "unchanged writes the stamp and the time, and leaves the version alone" do
    read([ entry("page", stamp: "1") ]) { text("A text.", note: "old") }
    travel 1.day
    reading = read([ entry("page", stamp: "2") ]) { |_, known| known.fetch("page").note == "old" ? Htmseek::UNCHANGED : flunk }

    assert_equal [ 1, 0, 0, 1 ], [ reading.present, reading.changed, reading.failed, versions ]
    assert_equal [ "2", "old", 0 ], known["page"].then { [ it.stamp, it.note, (Time.current - it.asked_at).round ] }
  end

  test "unchanged for a document that is not known fails that one, in words" do
    reading = read([ entry("new", stamp: "1"), entry("page", stamp: "1") ]) { |entry, _| entry.key == "new" ? Htmseek::UNCHANGED : text("A text.") }
    assert_equal [ 1, 1 ], [ reading.added, reading.failed ]
    assert_match(/new: .*unchanged.*not known/i, reading.error)
  end

  test "a note that cannot be kept fails its document, and the text that was there stays" do
    read([ entry("page", stamp: "1") ]) { text("A text.") }
    reading = read([ entry("page", stamp: "2") ]) { text("Another text.", note: "x" * 3_000) }
    assert_equal [ 1, 0, 1, "1" ], [ reading.failed, reading.changed, versions, known["page"].stamp ]
  end

  test "a document that is fetched anew without a note loses the one it had, and one that is unchanged keeps it" do
    read([ entry("page", stamp: "1") ]) { text("A text.", note: "etag-1") }
    read([ entry("page", stamp: "2") ]) { Htmseek::UNCHANGED }
    assert_equal [ "2", "etag-1" ], known["page"].then { [ it.stamp, it.note ] }
    read([ entry("page", stamp: "3") ]) { text("Another text.") }
    assert_equal [ "3", nil ], known["page"].then { [ it.stamp, it.note ] }
  end

  test "what is gone is still known, and what only another source lists is not" do
    read([ entry("page", stamp: "1"), entry("other", stamp: "1") ]) { text("A text.", note: "n") }
    read([ entry("other", stamp: "1") ]) { flunk }
    assert_equal [ true, "n" ], known["page"].then { [ it.gone, it.note ] }
    assert_empty make_source("second").attached.known
  end
end
