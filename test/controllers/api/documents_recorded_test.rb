require "test_helper"
require_relative "../../support/recorded_test"

# The versions of a document, and forgetting it. What was said of the fixture's is as the drawer asks.
class DocumentsRecordedTest < RecordedTest
  changes_memory

  setup { sign_in }

  recorded("documents/history") { get "/api/documents/#{article("28400376")}/history" }
  recorded("documents/version") { get "/api/documents/#{article("28400376")}/versions/1" }
  recorded("documents/version-none") { get "/api/documents/#{article("28400376")}/versions/7" }
  recorded("documents/forget") { post_json "/api/documents/#{article("28400376")}/forget" }

  recorded("documents/forgotten") do
    post_json "/api/documents/#{article("28400376")}/forget"
    get "/api/documents/forgotten"
  end

  # The fixture has no source of its own
  test "the answer is as recorded: documents/unfound" do
    source = make_source(collection:)
    Listing.note(source.id, { article("28400376") => nil })
    get "/api/documents/unfound?source=#{source.id}"
    assert_recorded("documents/unfound", names: { "source=#{source.id}" => "source=<source>" })
  end

  recorded "documents/unfound-none", "/api/documents/unfound?source=0"

  # The palette
  recorded "documents/find", "/api/find?q=leuk"
  recorded "documents/find-nothing", "/api/find?q="

  recorded("documents/restore") do
    id = article("28400376")
    post_json "/api/documents/#{id}/forget"
    post_json "/api/documents/#{id}/restore"
  end
end
