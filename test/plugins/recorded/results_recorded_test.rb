require "test_helper"
require_relative "../../support/recorded_test"

# What the search page is told. The fixture's memory is what is searched.
class ResultsRecordedTest < RecordedTest
  { "results/everything" => "results",
    "results/words" => "results?q=leukemia",
    "results/words-that-many-have" => "results?q=children",
    "results/filters" => "results?f=name.disease.Down+syndrome&f=term..diseases&y=-2010",
    "results/oldest-first" => "results?q=leukemia&s=oldest&p=2",
    "results/nothing" => "results?q=zzzzqqqq",
    "results/unknown" => "results?q=leukemia&f=facet.colour.red",
    "results/malformed" => "results?y=soon",
    "results/values" => "values?q=leukemia&of=name.disease&like=leu",
    "results/called" => "called?q=leukemia",
    "results/values-of-nothing" => "values?of=facet.colour" }.each do |name, path|
    recorded(name) { get "/api/#{path}" }
  end

  test "the answer is as recorded: results/close" do
    FakeModels.new(fixture).during { get "/api/close?q=sleep+apnea" }
    assert_recorded("results/close")
  end

  test "the answer is as recorded: results/close-total" do
    FakeModels.new(fixture).during { %w[close close/total].each { get "/api/#{it}?q=sleep+apnea" } }
    assert_recorded("results/close-total")
  end

  test "the answer is as recorded: results/by-meaning" do
    FakeModels.new(fixture).during { get "/api/results?q=sleep+apnea&m=1" }
    assert_recorded("results/by-meaning")
  end
end
