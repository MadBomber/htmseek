require "test_helper"
require_relative "../../support/accepts_a_query"

class ChartsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/charts"

  test "the answer has the years, a chart for each facet and level of terms, and the grid" do
    answer = ask_with("f=facet.room.hall")

    assert_equal [ 5, true, 12 ], answer.values_at("total", "exact", "of")
    assert_equal [ [ 1998, 1 ], [ 2001, 2 ], [ 2005, 2 ] ], answer["years"]["now"]
    assert_equal %w[of label under more values], answer["groups"].first.keys
    assert_includes answer["groups"].map { it["of"] }, "facet.room"
    assert_includes answer["groups"].map { it["of"] }, "term.beds."
    assert_equal [ [ 1998, 1998 ], [ 1999, 1999 ] ], answer["grid"]["spans"].first(2)
  end

  test "a bar says the number that the line beside the results says" do
    [ "", "q=shade", "f=facet.room.hall", "y=1999-2003&f=term..beds%3Anorth" ].each do |query|
      column = ask_at("results", query)["counts"]
      charts = ask_with(query)

      assert_equal column["years"], charts["years"], query
      [ *column["facets"], *column["terms"] ].each do |group|
        bars = charts["groups"].find { it["of"] == group["of"] }["values"]
        group["values"].reject { it["count"].zero? || it["filter"].start_with?("facet.lacks.") }.each { |value| assert_includes bars, value.slice("text", "count", "filter", "on"), "#{query} #{group["of"]}" }
      end
    end
  end

  test "an empty result and a result of one document are answered" do
    none = ask_with("q=zeppelin")
    assert_equal [ 0, [], nil ], [ none["total"], none["years"]["now"], none["grid"] ]

    one = ask_with("q=frost")
    assert_equal [ 1, [ [ 1998, 1 ] ], [ [ 1998, 1998 ] ] ], [ one["total"], one["years"]["now"], one["grid"]["spans"] ]
    assert(one["grid"]["rows"].all? { it["cells"] == [ 1 ] })
  end

  test "with a model that does not answer it is asked once, and the answer is not kept" do
    with_models(broken: { embedding_generator: RuntimeError.new("down") }) { get("/c/#{@shelf.slug}/api/charts?q=shade&m=1") }

    assert_response :success
    assert_equal [ :embedding_generator ], asked
    assert_match(/no-store/, response.headers["Cache-Control"])
  end

  private
    def ask_at(name, query) = get("/c/#{@shelf.slug}/api/#{name}?#{query}") && response.parsed_body
end
