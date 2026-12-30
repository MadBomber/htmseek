require "test_helper"
require "support/accepts_a_query"
require "support/statements"

# What Htmseek::PluginController gives a plugin's controller: the rooms of the tests' shelf ask a search
class PluginSearchTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  include Statements

  accepts_a_query "/api/x/shelf/rooms"

  test "it counts the stored values of a facet among the documents that match" do
    assert_equal({ "hall" => 5, "attic" => 4, "cellar" => 2 }, ask_with("")["rooms"])
    assert_equal({ "hall" => 3, "attic" => 2 }, ask_with("q=shade")["rooms"])
  end

  test "it says how many are left with one more value, and which of some documents match" do
    answer = ask_with("q=shade&with=hall&in=#{ids(:ferns, :lilies, :mint).join("-")}")

    assert_equal [ "q=shade", 6, 3, ids(:ferns, :mint).sort ], answer.values_at("query", "total", "left", "inside")
  end

  test "one filter too many is refused in a sentence" do
    filters = Array.new(Htmseek::Query::MOST_FILTERS) { "f=facet.keywords.k#{it}" }.join("&")

    assert_match(/at most/, ask_with("#{filters}&with=hall")["error"])
    assert_response :bad_request
  end

  test "what is worked out of a search is kept until the collection changes, for every page of it" do
    first = ask_with("q=shade")["titles"]

    assert_equal 6, first.size
    assert_empty statements_of { assert_equal first, ask_with("q=shade&p=2")["titles"] }.grep(/people/)
    @shelf.changed_now!
    assert_equal 1, statements_of { ask_with("q=shade")["titles"] }.grep(/people/).size
  end

  test "an endpoint that asks no search is not counted against a visitor, and reads no query" do
    Htmseek::Settings.set("core", "visitor_steps", 1, by: "me@example.org")
    3.times { get "/c/#{@shelf.slug}/api/x/shelf/items?y=soon" }

    assert_response :success
  end
end
