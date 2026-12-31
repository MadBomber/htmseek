require "test_helper"

class JobsHelperTest < ActionView::TestCase
  include SearchHelper

  test "how long something took" do
    assert_equal [ nil, "0 s", "0.065 s", "3.2 s", "42 s", "3 min 20 s" ], [ nil, 0.0, 0.0654, 3.21, 42.3, 200.4 ].map { seconds_in_words(it) }
  end

  test "what runs came to" do
    assert_equal [ "nothing was run", "3 finished", "3 finished and 1 to be tried again" ], [ {}, { "done" => 3 }, { "done" => 3, "again" => 1 } ].map { outcomes(it) }
  end

  test "what each process works on" do
    process = ->(kind, metadata = {}) { SolidQueue::Process.new(kind:, metadata:) }
    assert_equal [ "feeds and default, 2 threads", "jobs that wait for a time", "4 tasks", "the other processes" ],
                 [ process.("Worker", { queues: "feeds,default", pool_size: 2 }), process.("Dispatcher"), process.("Scheduler"), process.("Supervisor(async)") ].map { works_on(it, 4) }
  end

  test "what a job was about, with a link that cannot run a script" do
    document = make_document("a", title: "<Fern>", address: "javascript:alert(1)")
    subject  = JobBoard::Subjects::Subject.new(name: document.title, collection: @collection, document:)
    assert_match(/href="#".*&lt;Fern&gt;.* and 1 more/, about_job([ subject, subject ]))
    assert_match "–", about_job([])
    assert_equal "#{collection_path(@collection)}#/search/graph?f=only..7&d=7", subject_path(subject.with(place: 7))
    assert_equal collection_source_path(@collection, @source), subject_path(subject.with(source: @source))
  end
end
