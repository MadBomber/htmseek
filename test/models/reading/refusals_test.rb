require "test_helper"

# What a source lists and brings no document, from one reading to the next
class ReadingRefusalsTest < ActiveSupport::TestCase
  # A source that says for each key what a test wants, and notes which keys it is asked for
  class Answers
    attr_reader :asked

    # @param answers [Hash{Symbol => Object}] key => a text, an error to raise, or what an entry has: { doubt: "it was slow" }
    def initialize(answers, stamp:, complete:)
      @answers  = answers.transform_keys(&:to_s)
      @stamp    = stamp
      @complete = complete
      @asked    = []
    end

    def list = Htmseek::Listing.new(complete: @complete, entries: @answers.map { |key, answer| Htmseek::Entry.new(key:, stamp: @stamp, **(answer.is_a?(Hash) ? answer : {})) })

    def fetch(entry)
      @asked << entry.key
      answer = @answers.fetch(entry.key)
      answer.is_a?(Exception) ? raise(answer) : Htmseek::Document.new(title: entry.key, text: answer)
    end
  end

  SKIP = Htmseek::Skip.new("no text in it")
  GONE = Htmseek::Gone.new("404")

  setup { @source = make_source }

  # @return [Array(Reading, Array<String>)] what it came to, and the keys that were asked for
  def read(answers, stamp: "1", complete: true, source: @source)
    reader = Answers.new(answers, stamp:, complete:)
    [ source.add_reading({}).take(reader.list, reader:).refresh, reader.asked ]
  end

  def counts(reading) = reading.values.values_at(:found, :added, :changed, :gone, :skipped, :failed)

  def refused(source = @source) = source.refusals_dataset.order(:key).select_map(%i[key what reason tries])

  def forgotten(source = @source) = source.candidates.dropped.select_order_map(:key)

  test "a source that skips a document is not asked for it twice with one stamp" do
    first, asked = read({ scan: SKIP, text: "Text." })
    assert_equal [ [ 2, 1, 0, 0, 1, 0 ], %w[scan text], nil ], [ counts(first), asked, first.error ]
    assert_equal [ [ "scan", "skip", "no text in it", 1 ] ], refused

    second, asked = travel(29.days) { read({ scan: SKIP, text: "Text." }) }
    assert_equal [ [ 2, 0, 0, 0, 1, 0 ], 1, [] ], [ counts(second), second.present, asked ]
  end

  test "it is asked for with another stamp, after 30 days in any case, and when somebody wants it" do
    read({ scan: SKIP })
    assert_equal %w[scan], read({ scan: SKIP }, stamp: "2").last
    assert_empty read({ scan: SKIP }, stamp: "2").last
    travel(30.days + 1.minute) { assert_equal %w[scan], read({ scan: SKIP }, stamp: "2").last }
    @source.refusals_dataset.delete
    reading, asked = read({ scan: "It was read at last." }, stamp: "2")

    assert_equal [ %w[scan], 1, [] ], [ asked, reading.added, refused ]
  end

  test "fifty that are refused do not keep the fifty-first from being read" do
    @source.update(limit: 50)
    bad = (1..50).to_h { [ :"bad#{it}", ArgumentError.new("odd") ] }
    assert_equal [ 51, 1, 50, 0 ], read({ **bad, good: "Text." }).first.then { [ it.found, it.added, it.failed, it.left_over ] }

    reading, asked = read({ **bad, good: "Text.", better: "Text." })
    assert_equal [ 1, 50, 0, %w[better] ], [ reading.added, reading.skipped, reading.left_over, asked ]
  end

  test "a known document that is skipped now is neither failed nor gone, and keeps its text" do
    read({ page: "A text.", other: "Text." })
    reading, = read({ page: SKIP, other: "Text." }, stamp: "2")
    assert_equal [ [ 2, 0, 0, 0, 1, 0 ], [] ], [ counts(reading), forgotten ]

    reading, asked = read({ page: SKIP, other: "Text." }, stamp: "2")
    assert_equal [ [ 2, 0, 0, 0, 1, 0 ], [] ], [ counts(reading), asked ]
    assert_equal 1, read({ page: "Another text.", other: "Text." }, stamp: "3").first.changed
    assert_empty refused
  end

  test "one known page that says it is gone is lost, in a listing that does not name everything" do
    @source.update(own_settings: { when_deleted: "forget" })
    read({ page: "A text.", other: "Text." }, complete: false)
    reading, = read({ page: GONE, other: "Text." }, stamp: "2", complete: false)
    assert_equal [ [ 1, 0, 0, 1, 0, 0 ], %w[page] ], [ counts(reading), forgotten ]

    reading, asked = read({ page: GONE, other: "Text." }, stamp: "2", complete: false)
    assert_equal [ [ 1, 0, 0, 0, 0, 0 ], [], %w[page] ], [ counts(reading), asked, forgotten ], "it is still listed, and still gone"

    travel(61.minutes) { assert_equal %w[page], read({ page: "Back.", other: "Text." }, stamp: "2", complete: false).last }
    assert_equal [ [], [] ], [ forgotten, refused ]
  end

  test "when six of ten say that they are gone nothing is lost, and what is asked is only about them" do
    ten = (0..9).to_h { [ :"page#{it}", "Text #{it}." ] }
    @source.update(own_settings: { when_deleted: "forget" })
    read({ **ten, old: "Not listed any more." }, complete: false)
    @source.listings_dataset.update(last_seen_at: 1.day.ago)
    answers = { **ten, **ten.keys.first(6).index_with(GONE) }

    2.times do
      reading, asked = read(answers, stamp: "2", complete: false)
      assert_equal [ true, 0, 6, [] ], [ reading.held?, reading.gone, reading.missing.count, forgotten ]
      assert_empty ten.keys.first(6).map(&:to_s) - asked, "they are asked again as long as nobody has decided"
    end
    assert_equal 6, @source.held_reading.confirm(by: "ann@example.org")
    assert_equal ten.keys.first(6).map(&:to_s), forgotten
  end

  test "a page that was never read and is gone takes no place either" do
    @source.update(limit: 1)
    reading, asked = read({ dead: GONE, good: "Text." })
    assert_equal [ [ 1, 1, 0, 0, 0, 0 ], %w[dead good] ], [ counts(reading), asked ]

    assert_empty read({ dead: GONE, good: "Text." }).last
  end

  test "of a listing with a doubt only what is missing is gone" do
    read({ slow: "A text.", missing: "Text.", there: "Text." })
    reading, asked = read({ slow: { doubt: "it did not answer" }, there: "Text." })

    assert_equal [ [ 2, 0, 0, 1, 1, 0 ], [] ], [ counts(reading), asked ]
    assert_equal %w[slow there], @source.listings_dataset.where(gone_at: nil).join(:htmseek_documents, id: :document_id).select_order_map(:key)
    assert_equal [ [ "slow", "doubt", "it did not answer", 1 ] ], refused
    assert_equal [ 0, [] ], read({ slow: "A text.", there: "Text." }).first.then { [ it.skipped, refused ] }
  end

  test "an entry that is in doubt and gone at once fails, and nothing is taken for gone" do
    read({ page: "A text." })
    reading, = read({ page: { doubt: "it was slow", gone: true } })

    assert_equal [ 1, 0, 0, 0, 0, 1 ], counts(reading)
    assert_match(/in doubt and gone at once/, reading.error)
  end

  test "what is not listed any more is not remembered, unless the listing says little of that" do
    read({ scan: SKIP, text: "Text." })
    read({ text: "Text." }, complete: false)
    assert_equal 1, refused.size
    read({}) # held: it may be the source that is at fault
    assert_equal 1, refused.size
    read({ text: "Text." })
    assert_empty refused
    read({ scan: SKIP, text: "Text." })
    travel(61.days) { read({ text: "Text." }, complete: false) }
    assert_empty refused
  end

  test "what is refused is a matter of the source that asked" do
    other = make_source("other")
    read({ scan: SKIP })
    reading, = read({ scan: "Another reader makes a text of it." }, source: other)
    assert_equal [ 1, [], 1 ], [ reading.added, refused(other), refused.size ]

    assert_equal [ 1, 0 ], read({ scan: SKIP }).first.then { [ it.present, it.skipped ] }
    assert_empty refused
  end

  test "three thousand refusals are written, kept and let go of" do
    many    = (1..3_000).to_h { [ :"scan#{it}", SKIP ] }
    @source.stub(:limit, nil) { read(many) }
    reading, asked = read(many)

    assert_equal [ 3_000, 3_000, [] ], [ reading.found, reading.skipped, asked ]
    assert_equal 3_000, refused.size
    read({ text: "Text." })
    assert_empty refused
  end

  test "a document that has nothing any more is lost, and one that cannot be read keeps its text" do
    @source.update(own_settings: { when_deleted: "forget" })
    read({ note: "A text.", large: "Text." }, complete: false)
    empty   = Htmseek::Skip.new("it is empty now", keep: false)
    answers = { note: empty, large: Htmseek::Skip.new("it is too large"), new: empty }
    reading, = read(answers, stamp: "2", complete: false)

    assert_equal [ [ 2, 0, 0, 1, 2, 0 ], %w[note] ], [ counts(reading), forgotten ]
    assert_equal [ %w[large skip], %w[new withdrawn], %w[note withdrawn] ], refused.map { it.first(2) }
    assert_equal [ [], 0 ], read(answers, stamp: "2", complete: false).then { |second, asked| [ asked, second.gone ] }
    read({ **answers, note: "Written again." }, stamp: "3", complete: false)
    assert_empty forgotten
  end

  test "when more than half of ten were emptied, a person is asked" do
    ten = (0..9).to_h { [ :"note#{it}", "Text #{it}." ] }
    read(ten)
    reading, = read({ **ten, **ten.keys.first(6).index_with(Htmseek::Skip.new("it is empty now", keep: false)) }, stamp: "2")
    assert_equal [ true, 0 ], [ reading.held?, reading.gone ]
  end

  test "two hundred scans take no place from the files after them, at any reading" do
    @source.update(limit: 200)
    scans, files = (1..200).to_h { [ :"scan#{it}", SKIP ] }, (1..450).to_h { [ :"file#{it}", "Text #{it}." ] }
    came = Array.new(4) { read({ **scans, **files }).first.then { [ it.added, it.skipped, it.left_over ] } }

    assert_equal [ [ 200, 200, 250 ], [ 200, 200, 50 ], [ 50, 200, 0 ], [ 0, 200, 0 ] ], came
  end
end
