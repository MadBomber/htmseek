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

  recorded("documents/restore") do
    id = article("28400376")
    post_json "/api/documents/#{id}/forget"
    post_json "/api/documents/#{id}/restore"
  end
end
