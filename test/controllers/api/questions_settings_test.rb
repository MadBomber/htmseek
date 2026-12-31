require "test_helper"
require_relative "../../htmseek/crew_fakes"

# What an administrator sets about questions counts from the next one
class QuestionsSettingsTest < ActionDispatch::IntegrationTest
  WHO = "me@example.org"

  setup do
    Rails.cache.clear
    @garden = make_collection("Garden", domain: "garden")
  end

  teardown { [ Htmseek::Dataset.shelves, Htmseek::Crew.offices ].each(&:clear) }

  def set(key, value) = Htmseek::Settings.set("core", key, value, by: WHO)
  def ask(question = " ") = post(at("/api/ask", @garden), params: { question: }.to_json, headers: { "Content-Type" => "application/json" })
  def error = JSON.parse(response.body)["error"]

  test "a visitor may ask as often as the setting says" do
    set("visitor_questions", 1)
    ask
    assert_response :bad_request
    ask
    assert_response :too_many_requests
    set("visitor_questions", 3)
    ask
    assert_response :bad_request
  end

  test "who is signed in is not counted" do
    set("visitor_questions", 0)
    sign_in
    ask
    assert_response :bad_request
  end

  test "a question may be as long as the setting says, and the page is told" do
    set("question_length", 100)
    ask("a" * 101)
    assert_response :bad_request
    assert_match(/to 100 characters/, error)
    get collection_path(@garden)
    assert_equal 100, JSON.parse(css_select("script#htmseek").first.text)["longest_question"]
  end

  test "the model is the one that is set, for the crew and for the caretakers" do
    set("ask_model", "other-model")
    Htmseek::Caretakers.reset!
    assert_equal %w[other-model other-model], [ Htmseek::Crew::Model.new.name, Htmseek::Caretakers.settings[:model] ]
  ensure
    Htmseek::Caretakers.reset!
  end
end
