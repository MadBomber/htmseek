require "test_helper"
require_relative "../../support/recorded_test"

# What the views get before the first article is there
class EmptyRecordedTest < RecordedTest
  include MovedAnswers
  changes_memory

  setup do
    fixture.empty!
    forget_everything
    use_dataset(Htmseek::Dataset.read(collection.namespace))
  end

  test "an empty memory answers every view" do
    %w[names status overview drawing observatory/meaning search/choices ask/current ask/pages authors?q=lee
       knowledge/meta knowledge/graph knowledge/relations knowledge/leads knowledge/matrix articles/1 topics/0].each { |path| recorded_empty(path) }
    moved = reading_pubmed { moved_charts("") }
    get "/api/observatory/charts"
    assert_recorded("empty/observatory-charts") { with_moved_charts(it, moved) }
    FakeModels.new(fixture).during { post_json "/api/search", { q: "leukemia" } }
    assert_recorded("empty/search") { with_names(it) }
  end

  test "an empty memory has a Memory view" do
    sign_in
    caretakers.queue.look.finish
    %w[memory/caretakers memory/cases/tag_curator memory/closeness memory/life memory/notes memory/proposals].each { |path| recorded_empty(path) }
    get "/api/memory/health"
    assert_recorded("empty/memory-health") { sort_storage(it) }
  end

  private
    # The chart of the journals is there for a collection that reads PubMed, also before the first article
    def reading_pubmed
      source = make_source("empty", collection:, kind: "pubmed", where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/empty/")
      yield
    ensure
      source&.destroy
    end

    def recorded_empty(path)
      get "/api/#{path}"
      assert_recorded "empty/#{path.tr("/", "-").sub(/\?.*/, "")}"
    end
end
