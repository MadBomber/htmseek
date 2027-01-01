require "test_helper"
require "support/narrowing"

# What the Distributions tab draws. In a database, without a model
class ChartsTest < ActiveSupport::TestCase
  include Narrowing

  Charts = Htmseek::Charts

  setup { fill_shelves }

  def place = Htmseek::ResultSet::Place.new(@shelf, Htmseek.registry)

  def set_and_place(string = "", at = place) = [ Htmseek::ResultSet.new(Htmseek::Query.read(string), @shelf, place: at), at ]

  def charts(string = "") = Charts.new(*set_and_place(string)).to_h

  def grid(string = "") = Charts::Grid.new(*set_and_place(string))

  test "years are cut into at most eight parts of one length" do
    assert_equal [], Charts::Spans.of([])
    assert_equal [ [ 2001, 2001 ] ], Charts::Spans.of([ 2001 ])
    assert_equal [ [ 2001, 2001 ], [ 2002, 2002 ], [ 2003, 2003 ] ], Charts::Spans.of([ 2003, 2001 ])
    assert_equal [ [ 2000, 2002 ], [ 2003, 2005 ], [ 2006, 2006 ] ], Charts::Spans.of([ 2000, 2006 ], most: 3)
    assert_equal 8, Charts::Spans.of([ 1900, 2019 ]).size
  end

  test "the names are those that most documents have" do
    names = grid.names

    assert_equal [ "loam", "slug" ], names.first(2).map { it[:text] }
    assert_equal [ Charts::Grid::ROWS, names.map { it[:total] }.sort.reverse ], [ names.size, names.map { it[:total] } ]
    assert_equal "name.soil.loam", names.first[:filter]
  end

  test "a square says the total that narrowing to its name and years gives" do
    [ "", "q=shade", "f=facet.room.hall", "y=1999-2005", "f=name.plant.fern" ].each do |string|
      made = grid(string).to_h
      made[:rows].each do |row|
        made[:spans].zip(row[:cells]).each do |(first, last), count|
          chosen = result(string).narrowed { it.with(Htmseek::Query::Filter.read(row[:filter])).in_years(first..last) }
          assert_equal chosen.total, count, "#{string} #{row[:filter]} #{first}-#{last}"
        end
      end
    end
  end

  test "the parts lie within the years that were chosen" do
    assert_equal [ [ 2001, 2001 ], [ 2002, 2002 ], [ 2003, 2003 ], [ 2004, 2004 ], [ 2005, 2005 ] ], grid("y=2000-").to_h[:spans]
  end

  test "the grid asks once for each name, however many years and names there are" do
    made = grid("f=facet.room.hall")
    names, years = made.names, made.years
    asked = 0
    counting = Htmseek::ResultSet::Asking.instance_method(:facets)
    Htmseek::ResultSet::Asking.define_method(:facets) { |*given, **options| asked += 1 and counting.bind_call(self, *given, **options) }
    stub_const(Htmseek::ResultSet, :KEPT, 1) { names.each { made.counted(it, Charts::Spans.of(years)) } }
    assert_equal names.size, asked
  ensure
    Htmseek::ResultSet::Asking.define_method(:facets, counting) if counting
  end

  test "a chart says when a second value of it would widen the search" do
    widening = ->(string) { charts(string)[:groups].select { it[:widens] }.map { it[:of] } }

    assert_equal [], widening.("")
    assert_equal [ "facet.room" ], widening.("f=facet.room.hall")
  end

  test "there is no grid without a name or a date" do
    assert_nil grid("q=zeppelin").to_h
    assert_nil grid("q=loose+notes").to_h
  end

  test "a chart has the values beyond those of the column, and says that there are more" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    counts = result.counts

    keywords = Charts::Bars.new(counts).to_a.find { it[:of] == "facet.keywords" }
    assert_equal 4, counts.facets.find { it.of == "facet.keywords" }.values.size, "three and none"
    assert_equal [ 8, false, 1 ], [ keywords[:values].size, keywords[:more], keywords[:values].find { it[:text] == "none" }[:count] ]
    assert_equal [ 2, true ], Charts::Bars.new(counts, rows: 2).to_a.find { it[:of] == "facet.keywords" }.then { [ it[:values].size, it[:more] ] }
  end

  test "the bars stand from the most to the fewest, those of one count by their text" do
    value  = Data.define(:text, :count, :filter, :on)
    values = [ [ "c", 1 ], [ "b", 5 ], [ "a", 1 ], [ "d", 0 ] ].map { |text, count| value.new(text:, count:, filter: text, on: false) }
    group  = Data.define(:of, :label, :about, :more, :values).new("term.beds", "Beds", {}, false, values)

    assert_equal %w[b a c], Charts::Bars.new(nil).chart(group)[:values].map { it[:text] }
  end

  test "a chosen value is there however rare it is, and one that nothing has is not" do
    chosen = Charts::Bars.new(result("f=facet.keywords.lawn").counts, rows: 0).to_a.find { it[:of] == "facet.keywords" }

    assert_equal [ [ "lawn", true ] ], chosen[:values].map { it.values_at(:text, :on) }
    assert_empty Charts::Bars.new(result("q=zeppelin").counts).to_a
  end

  test "the answer reads no document, whatever its size" do
    Htmseek::Dataset.stub(:for, ->(*) { flunk "It reads the collection." }) do
      Htmseek::Dataset.stub(:part, ->(*) { flunk "It reads documents." }) do
        stub_const(Htmseek::ResultSet, :KEPT, 4) do
          assert_equal [ 12, false ], charts.values_at(:total, :exact).then { |total, _| [ total, total <= 4 ] }
        end
      end
    end
  end

  test "the years of the whole collection are counted once, whatever is searched" do
    make_document("undated", collection: @shelf, source: @main, now: :stored)
    result("q=shade").counts.years.all
    asked = 0
    counting = Htmseek::ResultSet::Asking.instance_method(:facets)
    Htmseek::ResultSet::Asking.define_method(:facets) { |*given, **options| asked += 1 and counting.bind_call(self, *given, **options) }
    set = result("q=sun")
    set.counts.years.all
    assert_equal 0, asked
  ensure
    Htmseek::ResultSet::Asking.define_method(:facets, counting) if counting
  end

  test "of everything it is counted once, until the collection changes" do
    first = charts
    Htmseek::ResultSet::Counts.stub(:new, ->(*) { flunk "Counted again." }) { assert_equal first, charts }
  end
end
