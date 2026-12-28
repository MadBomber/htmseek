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
end
