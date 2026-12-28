require "test_helper"
require "support/free_tags"
require "support/statements"

# HTM lists 1,000 tags of a level. Here one level has more than 5,000
class ManyTagsTest < ActiveSupport::TestCase
  include FreeTagging

  OFTEN = "term..own:labels:often".freeze

  setup { ManyTags.make(@collection, documents: 5_000) }

  def counts(string = "") = Htmseek::ResultSet.new(Htmseek::Query.read(string), @collection.refresh).counts
  def told(group) = group.values.to_h { [ it.text, it.count ] }

  test "the column, all values and a look for one by its name" do
    assert_equal 5_011, HTM.db[:tags].where(namespace: @collection.namespace).distinct.select_map(Sequel.function(:split_part, :name, ":", 3)).size

    column = counts.terms.sole
    limit  = Htmseek::Settings.section("core")["column_values"]
    assert_equal [ [ "often", 2_500 ], [ limit, true ] ], [ told(column).first, [ column.values.size, column.more ] ]
    assert_equal [ 500 ], told(column).values.drop(1).uniq

    all = counts.all_of("term.labels.")
    assert_equal [ 100, true, 2_500 ], [ all.values.size, all.more, told(all)["often"] ]
    assert_equal({ "one 4321" => 1 }, told(counts.all_of("term.labels.", like: "one 4321")))
    assert_equal({ "in 4321" => 1 }, told(counts.all_of("term..own:labels:group-1", like: "4321")))
    assert_empty counts.all_of("term.labels.", like: "nowhere").values
  end

  test "a look for a name counts within what is chosen" do
    chosen = "f=#{OFTEN.gsub(":", "%3A")}"
    assert_equal({ "one 4322" => 1 }, told(counts(chosen).all_of("term.labels.", like: "one 4322")))
    assert_empty counts(chosen).all_of("term.labels.", like: "one 4321").values
    assert_equal({ "often" => 2_500 }, told(counts.all_of("term.labels.", like: "OFTE")))
  end

  test "looking for one asks HTM once more, and only when there are more than it lists" do
    queries = statements_for { counts.all_of("term..own:labels:group-1", like: "4321") }
    assert_equal 0, queries.grep(/strpos/).size
  end

  private
    def statements_for(&) = extend(Statements).statements_of(&)
end
