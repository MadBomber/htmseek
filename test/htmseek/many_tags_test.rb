require "test_helper"
require "support/free_tags"
require "support/statements"

# HTM lists 1,000 tags of a level. Here one level has more than 5,000
class ManyTagsTest < ActiveSupport::TestCase
  include FreeTagging
  include Statements

  OFTEN = "term..own:labels:often".freeze

  setup { ManyTags.make(@collection, documents: 5_000) }

  def counts(string = "") = Htmseek::ResultSet.new(Htmseek::Query.read(string), @collection.refresh).counts
  def told(group) = group.values.to_h { [ it.text, it.count ] }

  test "the column, all values and a look for one by its name" do
    assert_equal 5_011, HTM.db[:tags].where(namespace: @collection.namespace).distinct.select_map(Sequel.function(:split_part, :name, ":", 3)).size

    column = counts.terms.sole
    limit  = Htmseek::Settings.section("core")["column_values"]
    assert_equal [ [ "Often", 2_500 ], [ limit, true ] ], [ told(column).first, [ column.values.size, column.more ] ]
    assert_equal [ 500 ], told(column).values.drop(1).uniq

    all = counts.all_of("term.labels.")
    assert_equal [ 100, true, 2_500 ], [ all.values.size, all.more, told(all)["Often"] ]
    assert_equal({ "One 4321" => 1 }, told(counts.all_of("term.labels.", like: "one 4321")))
    assert_equal({ "In 4321" => 1 }, told(counts.all_of("term..own:labels:group-1", like: "4321")))
    assert_empty counts.all_of("term.labels.", like: "nowhere").values
  end

  test "a look for a name counts within what is chosen" do
    chosen = "f=#{OFTEN.gsub(":", "%3A")}"
    assert_equal({ "One 4322" => 1 }, told(counts(chosen).all_of("term.labels.", like: "one 4322")))
    assert_empty counts(chosen).all_of("term.labels.", like: "one 4321").values
    assert_equal({ "Often" => 2_500 }, told(counts.all_of("term.labels.", like: "OFTE")))
  end

  test "HTM is asked once more only when its list was cut and has too few with the name" do
    asked = { "term..own:labels:group-1" => "4321", "term.labels." => "one" }.map { |of, like| again { counts.all_of(of, like:) } }
    assert_equal [ 0, 0, 1 ], [ *asked, again { counts.all_of("term.labels.", like: "one 4321") } ]
    assert_equal [ 100, true ], counts.all_of("term.labels.", like: "one").then { [ it.values.size, it.more ] }
  end

  test "tags that are looked for and were not counted are said to be there" do
    few = Htmseek::ResultSet::Counts::Rare.new("own:labels", "one", known: [ "own:labels:one-1" ]).then { |rare| @collection.within { rare.held } }
    assert_equal [ 1_001, 1_000, false ], [ few.size, few.count { it[:documents] }, few.map { it[:path] }.include?("own:labels:one-1") ]
    assert_nil few.last[:documents]

    all = counts("f=#{OFTEN.gsub(":", "%3A")}").all_of("term.labels.", like: "one 43")
    assert_equal [ 55, false ], [ all.values.size, all.more ]
  end

  test "there are said to be more when the look for rare tags was cut too" do
    rare = Htmseek::ResultSet::Counts::Rare
    cut  = Struct.new(:answer) { def in(_set) = answer }.new(rare::Answer.new(counts: {}, cut: true))
    rare.stub(:new, cut) { assert_equal [ [], true ], counts.all_of("term.labels.", like: "one 4321").then { [ it.values, it.more ] } }

    one    = rare.new("own:labels", "one")
    rows   = [ { path: "own:labels:one-1", documents: [ Document.first(key: "many-1").id ] }, { path: "own:labels:one-2", documents: nil } ]
    answer = one.stub(:held, rows) { @collection.refresh.within { one.in(Htmseek::ResultSet.new(Htmseek::Query.new, @collection)) } }
    assert_equal [ { "own:labels:one-1" => 1 }, true ], [ answer.counts, answer.cut ]
  end

  test "the drawer of one tag among thousands lists the first of those beside it, and says how many there are" do
    drawn = @collection.refresh.within do
      Htmseek::Reader.new(@collection).tag(HTM.db[:tags].where(namespace: @collection.namespace, name: "own:labels:one-4321").get(:id))
    end
    assert_equal [ "One 4321", 1, [ 5_000, 5_000, 1 ] ], [ *drawn.values_at(:name, :total), drawn[:path].pluck(:articles) ]
    assert_equal [ Htmseek::Reader::Tree::MOST, 10_000 ], [ drawn[:siblings].size, drawn[:siblings_total] ]
    assert_equal [ "Often", 2_500, [] ], drawn[:siblings].first.values_at(:name, :articles, :via)
    assert_equal [ [], false ], [ drawn[:children], drawn.key?(:children_total) ], "said only of a list that was cut"
  end

  test "the palette finds one tag among thousands by what is written, the one with just these words first" do
    find = ->(text) { @collection.refresh.within { Htmseek::Reader::Finder.new(text, titles: { "labels" => "Labels" }).to_a.select { it[:kind] == "tag" }.map { it.values_at(:name, :note) } } }
    assert_equal [ [ "One 432", "Labels" ], 8 ], [ find["one 432"].first, find["one 432"].size ]
    assert_equal [ [ "In 4321", "Labels, in Group 1" ] ], find["in 4321"]
    assert_equal [ [ "Often", "Labels" ] ], find["often"]
  end

  private
    # @return [Integer] how often the documents with a name were looked for
    def again(&) = statements_of(&).grep(/strpos/).size
end
