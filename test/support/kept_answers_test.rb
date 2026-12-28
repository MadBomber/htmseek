require "test_helper"

# What the application keeps of a collection, it keeps by its id and revision. The fixture
# gives out the same ones again, so nothing that is kept may outlive a test.
class KeptAnswersTest < ActiveSupport::TestCase
  # As a test of its own, which Minitest does not find
  def run_one(takes_back:, &body)
    Class.new(ActiveSupport::TestCase) do
      def self.runnable_methods = []
      self.takes_back = takes_back
      define_method(:test_one, &body)
    end.new("test_one").run.tap { assert_predicate it, :passed? }
  end

  [ true, false ].each do |takes_back|
    test "no answer about a whole collection outlives a test that #{takes_back ? "takes back" : "leaves"} what it writes" do
      run_one(takes_back:) { Htmseek::ResultSet.new(Htmseek::Query.new, fixture_collection).total }
      assert_empty Htmseek::ResultSet::Asking::ANSWERS.values
    end

    test "nor does a report about its health, when it #{takes_back ? "takes back" : "leaves"} what it writes" do
      run_one(takes_back:) { Htmseek::Health.report(fixture_collection) }
      assert_empty Htmseek::Health.instance_variable_get(:@reports)
    end
  end
end
