require "test_helper"
require_relative "../../support/recorded_test"

# The search view, with every filter its form has
class SearchRecordedTest < RecordedTest
  include MovedAnswers

  EXERCISE = "anthropology-education-sociology-and-social-phenomena:human-activities:exercise"

  { "plain" => { q: "resistance training in adults with Down syndrome" },
    "limit" => { q: "cytarabine", limit: 5 },
    "articles" => { q: "leukemia", scope: "articles" },
    "propositions" => { q: "nuchal translucency", scope: "propositions" },
    "timeframe" => { q: "screening", timeframe: "2015-01-01..2020-12-31" },
    "timeframe-from-question" => { q: "exercise last 5 years", timeframe: "auto" },
    "timeframe-as-of" => { q: "exercise", timeframe: "last year", now: "2022-06-01" },
    "entity" => { q: "survival", entity: "cytarabine" },
    "entity-unknown" => { q: "survival", entity: "unobtainium" },
    "entity-type" => { q: "treatment", entity_type: "chemical" },
    "branch-only" => { q: "strength", branch: EXERCISE },
    "branch-preferred" => { q: "strength", branch: EXERCISE, branch_mode: "prefer" },
    "status" => { q: "balance", status: "asserted" },
    "confidence" => { q: "balance", min_confidence: 0.5 },
    "rerank-on" => { q: "sleep apnea", rerank: "on" },
    "rerank-off" => { q: "sleep apnea", rerank: "off" },
    "author" => { q: "Klusmann" },
    "nothing-found" => { q: "zzzzqqqq" },
    "no-question" => { q: "  " },
    "too-long" => { q: "a" * 1001 },
    "not-text" => { q: "sleep", entity: 5 },
    "bad-time" => { q: "sleep", timeframe: "whenever it was" },
    "bad-status" => { q: "sleep", status: "guessed" } }.each do |name, request|
    test "the answer is as recorded: search/#{name}" do
      models.during { post_json "/api/search", request }
      assert_searched("search/#{name}")
    end
  end

  { "no-embedding-model" => :embedding, "no-tag-model" => :tag }.each do |name, model|
    test "the answer is as recorded: search/#{name}" do
      models.during(broken: [ model ]) { post_json "/api/search", { q: "sleep apnea" } }
      assert_searched("search/#{name}")
    end
  end
  recorded("search/not-json") { post_json "/api/search", "{nonsense" }
  recorded("search/not-an-object") { post_json "/api/search", "[1]" }
  recorded("search/too-large") { post_json "/api/search", %({"q":"#{"a" * Api::BaseController::LARGEST_BODY}"}) }
  recorded("search/too-many") { 21.times { post_json "/api/search", { q: "" } } }
  recorded "search/choices", "/api/search/choices"

  private
    # What was asked is noted before more is asked, see MovedAnswers
    def assert_searched(name) = assert_recorded(name) { with_names(it).then { |events| name == "search/articles" ? articles_as_they_were(events) : events } }

    # Articles were told by where they were from, now by who states them: nobody but a source does
    def articles_as_they_were(events)
      JSON.parse(JSON.generate(events).sub('status: \"asserted\"', 'metadata: {\"source\" => \"pubmed\"}'))
    end

    def models = FakeModels.new(fixture)
end
