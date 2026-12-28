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
      totals = []
      [ 43, 0 ].each do |total|
        run_one(takes_back:) { totals << Htmseek::ResultSet::Asking.new(Htmseek::ResultSet::Place.new(fixture_collection, Htmseek.registry)).keep(:made_up) { total } }
      end
      assert_equal [ 43, 0 ], totals
    end

    test "nor does what a plugin keeps in the same way, when it #{takes_back ? "takes back" : "leaves"} what it writes" do
      kept  = Htmseek::PerCollection.new { Htmseek::ResultSet::Asking::Kept.new }
      names = []
      %w[Ann Ben].each { |name| run_one(takes_back:) { names << kept[fixture_collection].at(1).keep(:names) { name } } }
      assert_equal %w[Ann Ben], names
    end

    test "nor does a report about its health, when it #{takes_back ? "takes back" : "leaves"} what it writes" do
      run_one(takes_back:) { Htmseek::Health.report(fixture_collection) }
      assert_empty Htmseek::Health.instance_variable_get(:@reports)
    end
  end
end
