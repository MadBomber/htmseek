require "test_helper"
require_relative "../../support/recorded_test"

# What everybody may read: the overview, the palette, the graph, the drawer,
# and the charts
class ViewsRecordedTest < RecordedTest
  # Every view
  recorded "htmseek/status", "/api/status"
  recorded "htmseek/names", "/api/names"
  recorded("htmseek/reload-visitor") { post_json "/api/reload" }
  recorded("htmseek/reload") { sign_in && post_json("/api/reload") }
  recorded "htmseek/overview", "/api/overview"
  recorded "htmseek/nothing-here", "/api/nothing"

  # The drawing of a search: of few enough to be drawn, and of too many
  recorded "drawing/some", "/api/drawing?f=name.disease.Down+syndrome&y=-2005"
  recorded "drawing/too-many", "/api/drawing"

  test "the graph to take away holds the data of the whole collection" do
    get "/export/graph.html"
    assert_equal [ 200, "text/html" ], [ response.status, response.media_type ]
    inside = response.body[%r{<script[^>]*type="application/json"[^>]*>(.*?)</script>}m, 1]
    graph  = JSON.parse(inside)
    assert_equal JSON.parse(JSON.generate({ **data.graph, title: collection.name, database: HTM.config.actual_database_name })), graph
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
  recorded "things/topic", "/api/topics/0"
  recorded("things/topic-last") { get "/api/topics/#{data.topics.size - 1}" }
  %w[articles propositions entities tags topics].each { |kind| recorded "things/no-#{kind}", "/api/#{kind}/999999999" }
  recorded "things/not-a-number", "/api/articles/first"
  recorded "things/number-too-large", "/api/articles/12345678901234567890"

  # The charts of the Distributions tab, and that of the teams
  { "all" => "", "narrowed" => "?q=leukemia&y=2000-", "no-article" => "?y=1950-1951" }.each do |name, query|
    recorded "charts/#{name}", "/api/charts#{query}"
  end
  recorded "authors/teams", "/api/x/authors/teams"

  # What went wrong is told to who is signed in only
  recorded("errors/broken-visitor") { broken { get "/api/overview" } }
  recorded("errors/broken") { sign_in && broken { get "/api/overview" } }

  private
    # The map is made in hundreds of steps, each from the last: another machine's
    # logarithm, different in the last bit, leads to another map, as good as this one
    def without_places(answer)
      map = answer["map"] or return answer
      answer.merge("map" => map.merge("faithful" => Recording::VARIES, "points" => map["points"].map { it.merge("x" => Recording::VARIES, "y" => Recording::VARIES) }))
    end

    def broken(&) = Htmseek::Overview.stub(:build, ->(_) { raise "it broke" }, &)
end
