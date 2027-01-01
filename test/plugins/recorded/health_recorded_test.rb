require "test_helper"
require_relative "../../support/recorded_test"

# What the memory view says of names that the published lists of medicine have
class HealthRecordedTest < RecordedTest
  test "how healthy the memory is" do
    sign_in
    # Other tests may have torn the index, see VectorIndexTest
    Htmseek::Memory::VectorIndex.stub(:fault, nil) { look_twice }
  end

  def look_twice
    { "health" => "", "health-again" => "?again=1" }.each do |name, query|
      get "/api/memory/health#{query}"
      assert_recorded("memory/#{name}") { sort_storage(it) }
    end
  end
end
