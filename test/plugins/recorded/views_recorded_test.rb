require "test_helper"
require_relative "../../support/recorded_test"

# What everybody may read: the palette, the graph, the drawer,
# and the charts
class ViewsRecordedTest < RecordedTest
  # Every view
  recorded "htmseek/nothing-here", "/api/nothing"

  # The drawing of a search: of few enough to be drawn, and of too many
  recorded "drawing/some", "/api/drawing?f=name.disease.Down+syndrome&y=-2005"
  recorded "drawing/too-many", "/api/drawing"

  test "the graph to take away holds the data of the search: of an empty one, all of a collection that is small enough to be drawn" do
    get "/export/graph.html"
    assert_equal [ 200, "text/html" ], [ response.status, response.media_type ]
    inside = response.body[%r{<script[^>]*type="application/json"[^>]*>(.*?)</script>}m, 1]
    taken  = JSON.parse(inside)
    get "/api/drawing"
    drawing = JSON.parse(response.body)
    assert_equal drawing.slice("total", "exact", "documents", "shared", "left_out", "links", "links_left_out"), taken.except("title", "wording", "details")
    assert_equal [ collection.name, drawing["documents"].map { it["id"].to_s }.sort ], [ taken["title"], taken["details"].keys.sort ]
  end

  # The drawer
  recorded("things/article") { get "/api/articles/#{article("28400376")}" }
  recorded("things/article-with-merged-entity") { get "/api/articles/#{article("29083768")}" }
  recorded("things/article-without-anything") { get "/api/articles/#{article("43130875")}" }
  recorded("things/proposition") { get "/api/propositions/#{data.article(article("28400376")).proposition_ids[2]}" }
  recorded("things/proposition-first") { get "/api/propositions/#{data.article(article("24196521")).proposition_ids.first}" }
  recorded("things/entity") { get "/api/entities/#{entity("cytarabine")}" }
  recorded("things/entity-everywhere") { get "/api/entities/#{entity("Down syndrome")}" }
  recorded("things/entity-merged-away") { get "/api/entities/#{data.rows[:entities].find { it[:merged_into_id] }[:id]}" }
  recorded("things/tag-mesh") { get "/api/tags/#{tag("exercise therapy")}" }
  recorded("things/tag-home-made") { get "/api/tags/#{data.tags.reject(&:vocabulary).max_by { [ it.article_ids.size, -it.id ] }.id}" }
  %w[articles propositions entities tags].each { |kind| recorded "things/no-#{kind}", "/api/#{kind}/999999999" }
  recorded "things/not-a-number", "/api/articles/first"
  recorded "things/number-too-large", "/api/articles/12345678901234567890"

  # The charts of the Distributions tab, and that of the teams
  { "all" => "", "narrowed" => "?q=leukemia&y=2000-", "no-article" => "?y=1950-1951" }.each do |name, query|
    recorded "charts/#{name}", "/api/charts#{query}"
  end
  recorded "authors/teams", "/api/x/authors/teams"

  # What went wrong is told to who is signed in only
  recorded("errors/broken-visitor") { broken { get "/api/charts" } }
  recorded("errors/broken") { sign_in && broken { get "/api/charts" } }

  private
    def broken(&) = Htmseek::Charts.stub(:new, ->(*, **) { raise "it broke" }, &)
end
