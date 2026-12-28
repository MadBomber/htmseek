require "test_helper"
require "support/accepts_a_query"
require "support/one_connection"
require "support/scripted_crew"

# A question is asked of the documents that match, as every view shows them
class QuestionsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  include OneConnection

  accepts_a_query "/api/ask", verb: :post, body: { question: "What eats hostas?" }, limit: "visitor_questions"

  setup do
    Rails.cache.clear
    @folder = Dir.mktmpdir
    [ @shelf, @attic ].each { |one| Htmseek::Crew.offices[one] = Htmseek::Crew::Office.new(one.slug, one.answers_namespace, pages: Htmseek::Crew::Pages.new(File.join(@folder, one.slug))) }
    Htmseek::Settings.set("core", "visitor_questions", 100, by: "me@example.org")
    Htmseek::Crew.model = CrewFakes::Model.new(gone: "There is no model.")
  end

  teardown do
    Htmseek::Crew.model = nil
    Htmseek::Crew.offices.clear
    FileUtils.remove_entry(@folder)
  end

  test "the page that is written says what it was asked of, and so does the list" do
    ask_with("q=shade&f=facet.room.hall")
    get at("/api/ask/pages", @shelf)
    page = response.parsed_body.sole
    assert_equal "q=shade&f=facet.room.hall", page["query"]
    get at("/api/ask/pages/#{page["id"]}", @shelf)
    assert_equal [ "q=shade&f=facet.room.hall", 3, 3 ], response.parsed_body.values_at("query", "total", "read")
    assert_empty response.parsed_body["evidence"].map { it["article_id"] } - ids(:ferns, :hostas, :mosses)
  end

  test "a question counts among all that asks a model, and looking does not" do
    Htmseek::Settings.set("core", "visitor_searches", 1, by: "me@example.org")
    5.times { get(at("/api/ask/pages", @shelf)) && assert_response(:success) }
    ask_with("q=shade")
    assert_response :success
    get at("/api/close?q=shade", @shelf)
    assert_response :too_many_requests
    ask_with("q=shade")
    assert_response :too_many_requests
    assert_match(/sign in/, response.parsed_body["error"])
  end

  test "a question that cannot be asked reads nothing" do
    Htmseek::Dataset.stub(:part, ->(*) { flunk "It is read for nothing." }) do
      post at("/api/ask", @shelf), params: JSON.generate(question: " ", query: "q=shade"), headers: { "CONTENT_TYPE" => "application/json" }
      assert_response :bad_request
    end
  end

  test "while an administrator holds the work of the models it says so" do
    ImportQueue.stub(:refusal, "An administrator holds the work.") { ask_with("q=shade") }
    assert_response :bad_request
    assert_equal "An administrator holds the work.", response.parsed_body["error"]
  end

  test "only a question that is taken changes whose question it is" do
    ask_with("q=shade")
    assert_match(/\Aasked=.*httponly/i, set_cookies.sole)
    [ "/api/ask/current", "/api/ask/pages" ].each { get(at(it, @shelf)) && assert_empty(set_cookies) }
    assert_equal 1, response.parsed_body.size

    Htmseek::Crew.stub(:start, ->(*) { raise Htmseek::Crew::Busy, "at work" }) { ask_with("q=shade") }
    assert_response :conflict
    assert_empty set_cookies
    get at("/", @shelf) # the page notes the collection, and leaves this alone
    assert_empty set_cookies.grep(/\Aasked=/)
    get at("/api/ask/pages", @shelf)
    assert_equal 1, response.parsed_body.size
  end

  private
    # @return [Array<String>]
    def set_cookies = Array(response.headers["Set-Cookie"]).flat_map(&:lines)

    # The run goes on in a thread of its own
    def answering(&) = super { on_one_connection(&) }
end

# What could be asked of them
class StartersControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery

  accepts_a_query "/api/ask/starters"

  test "the domain's questions are asked about what these documents name" do
    assert_equal [ { "text" => "What eats fern?", "articles" => 1 } ], ask_with("f=only..#{ids(:ferns).first}")["questions"]
    assert_empty ask_with("f=facet.room.cellar")["questions"]
  end
end
