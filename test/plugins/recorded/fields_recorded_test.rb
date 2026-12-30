require "test_helper"
require_relative "../../support/recorded_test"

# The tag of a vocabulary that most documents have, and that it says which vocabulary. A document and a
# proposition were recorded here as well while the others went through a shim for their old names; since the
# recordings were made anew (2.8b) those are things/article, things/article-without-anything and things/proposition.
class FieldsRecordedTest < RecordedTest
  recorded("fields/tag") { get "/api/tags/#{filed.id}" }

  test "a tag says of which vocabulary it is, by name" do
    names = data.tags.group_by(&:vocabulary).keys

    assert_equal [ "mesh", nil ].to_set, names.to_set
    get "/api/tags/#{filed.id}"
    assert_equal "mesh", response.parsed_body["vocabulary"]
  end

  private
    # @return [Htmseek::Dataset::Tag] one of a vocabulary, with the most articles
    def filed = data.tags.select(&:vocabulary).max_by { [ it.article_ids.size, -it.id ] }
end
