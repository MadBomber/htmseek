require "test_helper"
require "support/queue_rows"
require "support/statements"

class JobsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include QueueRows
  include Statements

  setup do
    @collection = make_collection("Plants", public: false)
    sign_in
  end

  # @param admin [Boolean]
  def sign_in_as(admin:)
    delete session_path
    User.create!(email_address: "ann@example.org", password: "long enough", admin:)
    post session_path, params: { email_address: "ann@example.org", password: "long enough" }
  end

  def board(**) = get(jobs_path(collection: @collection.slug, **)).then { assert_response(:success) }

  test "the page of an installation in which nothing happened" do
    board
    assert_select "#rail-jobs[aria-current=page]"
    assert_select ".tile", 6
    assert_select "#steps a.stackrow", Pipeline.new(@collection).steps.size
    assert_select ".columns a", 24
    assert_select "#processes .bad", /No worker/
    assert_select ".behind", 0
    board(span: "7d")
    assert_select ".columns a", 7
    assert_select ".spans [aria-current]", "Last 7 days"
  end

  test "it is of the collection in the address, else of the one visited last" do
    other = make_collection("Animals")
    get jobs_path
    assert_select "#steps h2", /Animals/
    get collection_path(@collection)
    get jobs_path
    assert_select "#steps h2", /Plants/
    get jobs_path(collection: other.slug)
    assert_select "#steps h2", /Animals/
    get jobs_path(collection: "nonsense")
    assert_response :not_found
  end

  test "each mark lists what is behind it, and one that is clicked again goes away" do
    document = failed_document("a")
    Run.create(job: "SweepJob", outcome: "done", seconds: 1.0)
    board(mark: "step:tags")
    assert_select "#steps .behind td", document.title
    assert_select "#steps a.stackrow[aria-current]" do |here, *|
      assert_not_includes here["href"], "mark"
    end
    board(mark: "error:HTM::TagError")
    assert_select "#errors .behind td", /odd reply/
    span = Run::Span.of("7d")
    board(span: "7d", mark: "time:#{span.key(span.starts.last)}")
    assert_select "#times .behind td", "Look for steps that got lost"
    board(mark: "step:<script>")
    assert_select ".behind", 0
  end

  test "what documents and errors say is shown as text" do
    failed_document("a", title: "<b>Bold</b>", error: HTM::TagError.new("<i>odd</i>"))
    board(mark: "step:tags")
    assert_select ".behind b, .behind i, #errors .stackrow i", 0
  end

  test "only an administrator is told a folder of the server, and and/or stays whole" do
    failed_document("a", error: HTM::TagError.new("neither and/or both of /srv/private/notes/b.txt could be read"))
    pages = -> { [ "#errors .stackrow small", ".behind" ].map { |at| css_select(at).text } }
    board(mark: "step:tags")
    pages.call.each { assert_includes it, "neither and/or both of /srv/private/notes/b.txt could be read" }

    sign_in_as(admin: false)
    board(mark: "step:tags")
    pages.call.each { assert_includes it, "neither and/or both of b.txt could be read" }
    assert_not_includes response.body, "/srv/private"
  end

  test "to run one again leaves the others" do
    one, other = failed_document("a"), failed_document("b")
    board(mark: "step:tags")
    assert_select ".behind tbody form", 2
    HTM::StepFailures.stub(:enqueue, true) { post jobs_retries_path, params: { collection: @collection.slug, step: "tags", document: one.id } }
    assert_redirected_to jobs_path
    assert_equal %w[waiting failed], [ one, other ].map { state_of(it) }
    HTM::StepFailures.stub(:enqueue, true) { post jobs_retries_path, params: { collection: @collection.slug, error: "HTM::TagError" } }
    assert_equal "waiting", state_of(other)
    follow_redirect!
    assert_select ".notice", "1 document will be tried again."
  end

  test "to run again needs to say what" do
    failed = failed_document("a")
    post jobs_retries_path, params: { collection: @collection.slug }
    assert_response :bad_request
    assert_equal "failed", state_of(failed)
  end

  test "kept answers that failed are told and tried again" do
    note = @collection.answers { Htmseek::Memory.with("Atlas Crew", namespace: @collection.answers_namespace) { |htm| without_models { htm.remember("Said so.") } } }
    @collection.answers { HTM::StepFailures.record([ note ], :embedding, IOError.new("away")) }
    board
    assert_select ".kept", /0 wait, 1 failed/
    HTM::StepFailures.stub(:enqueue, true) { post jobs_retries_path, params: { collection: @collection.slug, answers: 1 } }
    board
    assert_select ".kept", /1 wait, 0 failed/
  end

  test "an administrator holds the work of the models, and lets it go on" do
    post jobs_hold_path
    board
    assert_select "#held", /me@example.org/
    assert_select ".tile b", "held"
    assert_predicate ImportQueue.steps, :paused?
    delete jobs_hold_path
    board
    assert_select "#held", 0
    assert_not_predicate ImportQueue.steps, :paused?

    ImportQueue.hold("no server")
    board
    assert_select "#held", /no server/
  end

  test "who is no administrator reads and runs again, and does no more" do
    left = failed_job(SweepJob.new)
    sign_in_as(admin: false)
    board
    assert_select "form[action='#{jobs_hold_path}']", 0
    get jobs_list_path(state: "failed")
    assert_select "td form", 1
    [ -> { post jobs_hold_path }, -> { delete jobs_hold_path }, -> { delete jobs_leftover_path(left) } ].each { it.call && assert_response(:forbidden) && assert_select(".empty", /not an administrator's, and may not do this/) }
    assert_not_predicate ImportQueue.current, :held?
    patch jobs_leftover_path(left)
    assert_redirected_to jobs_list_path(state: "failed")
    assert_not SolidQueue::FailedExecution.exists?(left.id)
  end

  test "a failed job is discarded by an administrator" do
    left, step = failed_job(SweepJob.new), failed_job(step("GenerateTagsJob", node_id: 1))
    get jobs_list_path(state: "failed")
    assert_select "tbody tr", 1
    delete jobs_leftover_path(left)
    assert_equal [ step.id ], SolidQueue::FailedExecution.ids
    [ left, step ].each { delete(jobs_leftover_path(it)) && assert_response(:not_found) }
  end

  test "the lists have pages, and one for each queue" do
    30.times { in_queue(TickJob.new) }
    get jobs_list_path
    assert_select "tbody tr", 25
    assert_select ".pages a", "Next"
    get jobs_list_path(page: 2, queue: "feeds")
    assert_select "tbody tr", 5
    assert_select ".pages a", "Before"
    get jobs_list_path(state: "nonsense", page: "x")
    assert_response :success
  end

  test "a visitor is sent to the login, and learns no name of a private collection" do
    document = failed_document("a", title: "Secret fern")
    in_queue(step("GenerateTagsJob", node_id: document.node_id))
    delete session_path
    [ jobs_path, jobs_path(collection: @collection.slug, mark: "step:tags"), jobs_list_path, jobs_path(collection: "nonsense") ].each do |path|
      get path
      assert_redirected_to new_session_path
      assert_no_match(/Plants|Secret/, response.body)
    end
    get jobs_path(collection: @collection.slug)
    follow_redirect!
    assert_no_match(/Plants|Secret/, response.body)
  end

  test "a page of rows makes a fixed number of queries" do
    counts = [ 1, 12 ].map do |count|
      count.times { failed_document("#{count}-#{it}") }
      board(mark: "step:tags")
      statements_of { board(mark: "step:tags") }.grep(/\(\d+\.\d+s\)/).size
    end
    assert_equal counts.first, counts.last
  end
end
