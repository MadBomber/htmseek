require "test_helper"
require_relative "../../support/recorded_test"

# The answers of step 2.4 as they are, with what RecordedShape gives its old name
# or takes away for the older recordings: venue, pieces, the facets with their
# labels and addresses, and a tag's vocabulary
class FieldsRecordedTest < RecordedTest
  recorded("fields/article", shape: nil) { get "/api/articles/#{article("28400376")}" }
  recorded("fields/article-without-anything", shape: nil) { get "/api/articles/#{article("43130875")}" }
  recorded("fields/tag", shape: nil) { get "/api/tags/#{filed.id}" }
  recorded("fields/proposition", shape: nil) { get "/api/propositions/#{data.article(article("28400376")).proposition_ids[2]}" }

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
