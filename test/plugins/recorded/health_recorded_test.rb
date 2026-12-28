require "test_helper"
require_relative "../../support/recorded_test"

# What the memory view says of names that the published lists of medicine have
class HealthRecordedTest < RecordedTest
  # What other tests took back may have torn the graph of the index of the vectors, and the report says so
  setup { HTM.db.run("REINDEX INDEX idx_nodes_embedding") }

  test "how healthy the memory is" do
    sign_in
    { "health" => "", "health-again" => "?again=1" }.each do |name, query|
      get "/api/memory/health#{query}"
      assert_recorded("memory/#{name}") { sort_storage(it) }
    end
  end
end
