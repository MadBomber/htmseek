require "test_helper"

# Reading feeds and importing articles, without PubMed, a model or a memory
class ImportTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @feed = make_feed
    @article = Article.create!(pmid: "1", title: "One", content: "One")
    @feed.feed_articles.create!(article: @article)
  end

  # Imports the next article with +import+ in the place of HTM
  def import_next(models: -> { }, &import)
    stand_in = Struct.new(:article) { define_method(:call) { import.call(article) } }
    PubmedImport.stub(:check_models!, models) { PubmedImport.stub(:new, ->(article) { stand_in.new(article) }) { ImportNextArticleJob.perform_now } }
    @article.reload
  end

  test "an article is imported, and the web server hears of it" do
    assert_difference("ImportQueue.revision", 1) { import_next { 42 } }
    assert_equal [ "imported", 42 ], [ @article.state, @article.node_id ]
    assert_enqueued_with(job: TagWithMeshJob)
    assert_enqueued_with(job: AddAffiliationsJob)
  end

  test "while articles wait, the next is asked for" do
    @feed.feed_articles.create!(article: Article.create!(pmid: "2", title: "Two", content: "Two"))
    import_next { 42 }
    assert_enqueued_with(job: ImportNextArticleJob)
  end

  test "without the models no article is touched and the queue waits" do
    import_next(models: -> { raise Htmseek::Crew::Model::Unreachable, "LM Studio does not answer" }) { flunk }
    assert_equal [ "waiting", 0 ], [ @article.state, @article.attempts ]
    assert_predicate ImportQueue.current, :held?
    import_next { flunk }
    travel(6.minutes) { import_next { 42 } }
    assert_predicate @article, :imported?
    assert_nil ImportQueue.current.trouble
  end

  test "what may pass is tried three times, then the article failed" do
    2.times { import_next { raise PubmedImport::Unfinished, "Not finished: tags" } && assert_predicate(@article, :waiting?) }
    import_next { raise PubmedImport::Unfinished, "Not finished: tags" }
    assert_equal [ "failed", "Unfinished: Not finished: tags" ], [ @article.state, @article.error ]
  end

  test "what will not pass fails at once" do
    import_next { raise HTM::ValidationError, "too long" }
    assert_predicate @article, :failed?
  end

  test "a feed is read and its articles queued" do
    stub_request(:get, @feed.url).to_return(body: feed_xml(1, 2))
    run = @feed.check
    perform_enqueued_jobs(only: CheckFeedJob)
    assert_equal [ "finished", 1, 1 ], run.reload.then { [ it.state, it.present, it.added ] }
    assert_enqueued_with(job: ImportNextArticleJob)
  end

  test "a feed that cannot be read says so" do
    [ { status: 500 }, { body: "<html><p>no" } ].each do |answer|
      stub_request(:get, @feed.url).to_return(**answer)
      run = @feed.check
      perform_enqueued_jobs(only: CheckFeedJob)
      assert_predicate run.reload, :failed?
      assert_match "PubMed could not be read", run.error
    end
  end

  test "the trouble is over as soon as the models answer again" do
    ImportQueue.hold("LM Studio does not answer")
    during = :not_run
    travel(6.minutes) { import_next { during = ImportQueue.current.trouble; 42 } }

    assert_nil during
  end

  test "the note on MeSH speaks of a rest only if there is one" do
    job = TagWithMeshJob.new

    assert_equal "Every article has its headings.", job.send(:report, 2, 2)
    assert_match(/\A1 of 2 articles/, job.send(:report, 1, 2))
  end

  test "every minute the feeds that are due are read and a stalled import goes on" do
    @feed.update!(next_check_at: 1.minute.ago)
    TickJob.perform_now
    assert_enqueued_with(job: CheckFeedJob)
    assert_enqueued_with(job: ImportNextArticleJob)
    @article.update!(state: "importing")
    clear_enqueued_jobs
    TickJob.perform_now
    assert_no_enqueued_jobs
  end
end
