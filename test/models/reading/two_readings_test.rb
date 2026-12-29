require "test_helper"
require "htmseek/contracts"

# The contract of two readings, tried on the shelf
class TwoReadingsTest < ActiveSupport::TestCase
  include Htmseek::Contracts::Reading

  Shelf = Htmseek::Shelf

  setup do
    Shelf.reset!
    Shelf.items["ferns"] = { title: "Ferns", text: "Ferns like shade." }
    Shelf.items["slugs"] = { title: "Slugs", text: "Slugs eat hostas." }
  end

  teardown { Shelf.reset! }

  def source(**settings) = Shelf::Source.new(attached(where: "main", settings: settings.transform_keys(&:to_s)))

  def counts(came) = [ came.found, came.added, came.changed, came.gone, came.failed ]

  test "what is changed, added and taken away between the two is counted" do
    first, second = read_twice(source) do
      Shelf.items["ferns"] = { title: "Ferns", text: "Ferns like rain." }
      Shelf.items["moss"]  = { title: "Moss", text: "Moss is damp." }
      Shelf.items.delete("slugs")
    end

    assert_equal [ [ 2, 2, 0, 0, 0 ], [ 2, 1, 1, 1, 0 ] ], [ counts(first), counts(second) ]
    assert_equal [ %w[ferns slugs], %w[ferns moss] ], [ first.keys, second.keys ]
  end

  test "the settings of the source count, its limit and its policies too" do
    first, second = read_twice(source(limit: 1, when_deleted: "keep")) { Shelf.items.delete("ferns") }

    assert_equal [ 1, 1 ], [ first.added, first.left_over ]
    assert_equal [ 1, %w[ferns slugs] ], [ second.gone, second.keys ]
  end

  test "a setting that nobody could save is told to the source all the same" do
    told = nil
    mine = Class.new(Shelf::Source) { define_method(:list) { (told = attached.settings["limit"]) && super() } }
    first, = read_twice(mine.new(attached(where: "main", settings: { "limit" => 0 }))) { nil }

    assert_equal [ 0, 2 ], [ told, first.added ]
  end

  test "a source that is down makes a reading that failed, and changes nothing" do
    _, second = read_twice(source) { Shelf.down! }

    assert_equal [ "failed", "The shelf cannot be reached", %w[ferns slugs] ], [ second.state, second.error, second.keys ]
  end

  test "a source says of each document that it skips whether what was read before still stands" do
    { "it is too large now" => true, "it is empty now" => false }.each do |reason, keep|
      Shelf.items["ferns"] = { title: "Ferns", text: "Ferns like shade." }
      full = -> { Shelf.items.dig("ferns", :text) }
      mine = Class.new(Shelf::Source) { define_method(:fetch) { |entry| full.call.empty? && entry.key == "ferns" ? raise(Htmseek::Skip.new(reason, keep:)) : super(entry) } }
      _, second = read_twice(mine.new(attached(where: "main"))) { Shelf.items["ferns"] = { title: "Ferns", text: "" } }

      came = [ second.gone, second.skipped, second.failed, second.keys ]
      assert_equal keep ? [ 0, 1, 0, %w[ferns slugs] ] : [ 1, 0, 0, %w[slugs] ], came, reason
    end
  end

  test "it is the test's own class that reads, and no model is asked" do
    mine = Class.new(Shelf::Source) { def list = super.with(complete: false) }
    asked = []
    HTM::StepFailures.stub(:enqueue, ->(*given, **) { asked << given }) do
      _, second = read_twice(mine.new(attached(where: "main"))) { Shelf.items.delete("ferns") }
      assert_equal 0, second.gone
    end
    assert_empty asked
  end

  # @yieldparam entry [Htmseek::Entry] of the ferns; what comes back takes its place
  def about_ferns(&change)
    Class.new(Shelf::Source) { define_method(:list) { super().then { |all| all.with(entries: all.entries.map { it.key == "ferns" ? change.call(it) : it }) } } }.new(attached(where: "main"))
  end

  test "a doubt, a refusal and their reasons are told, reading after reading" do
    said  = nil
    ferns = about_ferns { said ? it.with(doubt: said) : it }
    came  = read_in_turn(ferns, -> { said = "it was slow" }, -> { said = nil })

    assert_equal [ {}, { "ferns" => [ "doubt", "it was slow" ] }, {} ], came.map(&:refused)
    assert_equal [ %w[ferns slugs] ] * 3, came.map(&:keys)
  end

  test "losses that a person has to look at are told, until they are back" do
    ten  = (1..10).to_h { [ "book#{it}", { title: "Book #{it}", text: "Text #{it}." } ] }
    Shelf.items.replace(ten)
    came = read_in_turn(source(limit: 50), -> { Shelf.items.replace(ten.first(3).to_h) }, -> { nil }, -> { Shelf.items.replace(ten) })

    assert_equal [ false, true, true, false ], came.map(&:held)
    assert_equal [ 0, 7, 7, 0 ], came.map { it.missing.size }
    assert_equal [ 10 ], came.map { it.keys.size }.uniq
  end

  test "a source that goes away part-way through stores nothing, and is read when it is back" do
    down  = true
    mine  = Class.new(Shelf::Source) { define_method(:fetch) { |entry| entry.key == "slugs" && down ? raise(Htmseek::Unavailable, "It went away") : super(entry) } }
    broken, whole = read_twice(mine.new(attached(where: "main"))) { down = false }

    assert_equal [ "failed", "It went away", [] ], [ broken.state, broken.error, broken.keys ]
    assert_equal [ "finished", 2 ], [ whole.state, whole.added ]
  end

  test "its place is checked before every reading, as the application does" do
    problem = nil
    mine    = Class.new(Shelf::Source) { define_singleton_method(:check) { |where| [ *problem ] } }
    _, second, third = read_in_turn(mine.new(attached(where: "main")), -> { problem = "There is no such shelf" }, -> { problem = nil })

    assert_equal [ "failed", "finished" ], [ second.state, third.state ]
    assert_match(/There is no such shelf/, second.error)
  end

  test "a document that is forgotten and comes back asks no model either" do
    ferns = Shelf.items["ferns"]
    came  = read_in_turn(source, -> { Shelf.items.delete("ferns") }, -> { Shelf.items["ferns"] = ferns })
    assert_equal [ %w[ferns slugs], %w[slugs], %w[ferns slugs] ], came.map(&:keys)
  end
end
