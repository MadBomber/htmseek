require "test_helper"
require_relative "recorded_shape"

# What the shim may not hide
class RecordedShapeTest < ActiveSupport::TestCase
  def facet(key, *values) = { "key" => key, "label" => key, "values" => values.map { { "text" => it, "address" => nil } } }

  ARTICLE = { "kind" => "article", "name" => "A", "id" => 1, "url" => "u", "venue" => "Cell", "people" => %w[Ann Bo], "pieces" => 1, "date" => "2026" }.freeze

  def old(*more, **changes) = RecordedShape.old({ **ARTICLE, "facets" => [ facet("journal", "Cell"), facet("authors", "Ann", "Bo"), *more ], **changes.transform_keys(&:to_s) })

  test "an article is as it was" do
    assert_equal({ "kind" => "article", "name" => "A", "id" => 1, "pmid" => "5", "doi" => nil, "pmcid" => nil, "url" => "u", "authors" => %w[Ann Bo], "journal" => "Cell", "date" => "2026" }, old(facet("pmid", "5")))
  end

  test "every value of a facet is compared, and a facet that is new is seen" do
    assert_equal %w[5 6], old(facet("pmid", "5", "6"))["pmid"]
    assert_equal({ "year" => "2026" }, old(facet("year", "2026"))["facets"])
  end

  test "what is said twice has to be the same" do
    assert_equal({ "journal" => "Nature" }, old(venue: "Nature")["twice"])
    assert_equal({ "authors" => "Ann" }, old(people: %w[Ann])["twice"])
  end

  test "several pieces, another vocabulary and another kind of thing are seen" do
    assert_equal 2, old(pieces: 2)["pieces"]
    assert_equal [ { "mesh" => true }, { "mesh" => false }, { "mesh" => "plants" } ], [ "mesh", nil, "plants" ].map { RecordedShape.old({ "vocabulary" => it }) }
    assert_equal({ "stands_for" => [ 1, { "kind" => "tag", "id" => 2 } ] }, RecordedShape.old({ "stands_for" => [ { "kind" => "article", "id" => 1 }, { "kind" => "tag", "id" => 2 } ] }))
  end
end
