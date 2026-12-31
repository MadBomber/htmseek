require "test_helper"
require "support/scripted_models"
require "support/shelves"
require "support/many_documents"
require "support/statements"

# What got lost is found again
class SweepTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves
  include Statements

  setup do
    @source = attach_shelf
    put(ferns: "Ferns like shade.", hostas: "Slugs like hostas.", moss: "Moss likes rain.")
    @source.add_reading({}).take(@source.reader.list)
  end

  def sweep(queued = {}) = Htmseek::Memory::Sweep.new(@collection, queued).call
  def states = %w[ferns hostas moss].map { state_of(book(it)) }

  # Does some of the jobs that wait; the worker is killed then, and the queue with it
  def work_and_die(jobs)
    jobs.times { do_step(waiting_steps.first) }
    clear_enqueued_jobs
  end

  test "whenever the worker is killed, the next sweep brings every step to its end" do
    with_models do
      ImportNextDocumentJob.perform_now
      [ 0, 2, 5 ].each do |jobs|
        work_and_die(jobs)
        assert_includes states, "waiting"
        SweepJob.perform_now
      end
      work
      assert_equal %w[done done done], states
      assert_equal [ 0, 0 ], [ sweep, HTM.db[:step_failures].count ]
      assert(%w[ferns hostas moss].all? { book(it).imported_at })
    end
  end

  test "an embedding of a proposition that was lost is asked for too" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      made = @collection.within { HTM::Models::Node.extracted_propositions.select_map(:id) }
      HTM.db[:nodes].where(id: made, namespace: @collection.namespace).update(embedding: nil)
      clear_enqueued_jobs
      assert_equal made.size, sweep
      assert_equal made.sort.map { [ "GenerateEmbeddingJob", it ] }, queued_steps.sort_by(&:last)
    end
  end

  test "what still waits in the queue is not asked for twice" do
    with_models do
      ImportNextDocumentJob.perform_now
      clear_enqueued_jobs
      ids = %w[ferns hostas moss].map { book(it).node_id }
      assert_equal 4, sweep({ embedding: ids.to_set, tags: ids.to_set, propositions: ids.first(2).to_set })
    end
  end

  test "relations that were lost are asked for again, and those that were found, or none, are not" do
    with_models do
      ImportNextDocumentJob.perform_now
      do_step(waiting_steps.find { !it["arguments"].first.end_with?("RelationshipsJob") }) while waiting_steps.any? { !it["arguments"].first.end_with?("RelationshipsJob") }
      clear_enqueued_jobs
      assert_operator sweep, :>, 0
      assert_equal [ "GenerateRelationshipsJob" ], queued_steps.map(&:first).uniq
      work
      HTM.db[:node_relationships].where(source_id: HTM.db[:nodes].where(namespace: @collection.namespace).select(:id)).delete
      assert_equal 0, sweep
    end
  end

  test "relations that failed for good make the document failed, and a person can have them looked for again" do
    with_models do
      ImportNextDocumentJob.perform_now
      HTM::Jobs::GenerateRelationshipsJob.stub(:relate, ->(*) { raise HTM::ValidationError, "odd" }) { work }
      assert_equal %w[failed failed failed], states
      assert_equal [ "Relationships", "odd" ], Pipeline::Failures.new(@collection, @source.listed_documents).first(1).first.then { [ it.step, it.message ] }
      Pipeline::Failures.new(@collection, @source.listed_documents).retry
      work
      assert_equal %w[done done done], states
    end
  end

  test "what no model answers for, day after day, is given up after some sweeps, until a person asks" do
    fail_again = -> { @collection.within { HTM::StepFailures.record([ book("ferns").node_id ], :tags, IOError.new("timeout"), attempts: 6) } }
    with_models do
      ImportNextDocumentJob.perform_now
      work
      @collection.within { HTM::EnrichmentStamp.clear(book("ferns").node_id, :tags) }
      asked = 6.times.map { fail_again.call && sweep.tap { clear_enqueued_jobs } }
      assert_equal [ 1, 1, 1, 0, 0, 0 ], asked
      assert_equal "failed", state_of(book("ferns"))

      Pipeline::Failures.new(@collection, @source.listed_documents).retry
      clear_enqueued_jobs
      assert_equal 1, fail_again.call && sweep
      work
      assert_equal "done", state_of(book("ferns"))
      @collection.within { HTM::EnrichmentStamp.clear(book("ferns").node_id, :tags) }
      sweep && clear_enqueued_jobs
      assert_equal [ 1, 1, 1, 0 ], 4.times.map { fail_again.call && sweep.tap { clear_enqueued_jobs } }, "it was done in between, so it counts anew"
    end
  end

  test "a step that was given up as no model answered is tried again, one that cannot succeed is not" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      @collection.within do
        HTM.db[:nodes].where(id: [ book("ferns"), book("moss") ].map(&:node_id), namespace: @collection.namespace).update(embedding: nil)
        HTM::StepFailures.record([ book("ferns").node_id ], :embedding, IOError.new("no server"), attempts: 6)
        HTM::StepFailures.record([ book("moss").node_id ], :embedding, HTM::ValidationError.new("too long"))
      end
      assert_equal %w[failed done failed], states
      sweep
      assert_equal %w[waiting done failed], states
      assert_includes queued_steps, [ "GenerateEmbeddingJob", book("ferns").node_id ]
    end
  end

  test "a document that nobody works on any more is let go, and one collection does not spoil it for another" do
    old, new = make_document("old", now: :storing), make_document("new", now: :storing)
    old.update(started_at: 2.hours.ago)
    Htmseek::Memory::Sweep.stub(:new, ->(*) { raise "odd" }) { assert_nothing_raised { SweepJob.perform_now } }
    assert_equal [ true, false ], [ old, new ].map { it.refresh.started_at.nil? }
  end

  # @return [Array<Array(Integer, Symbol)>] memory and step of each job that the block asks for; none of them is put into the queue
  def asked_for(&)
    asked = []
    HTM::StepFailures.stub(:enqueue, ->(node_id, step, **) { asked << [ node_id, step ] }, &)
    asked
  end

  test "a large collection is gone through in slices, none twice and none left out, and no query has a longer list" do
    ManyDocuments.make(@collection, documents: 1200)
    make_document("gone", now: :stored).update(forgotten_at: Time.current, forgotten_by: "ann@example.org")
    memories = @collection.within { HTM::Models::Node.select_map(:id) }
    sweeps   = Htmseek::Memory::Sweep.new(@collection, { tags: memories.first(200).to_set })

    assert_equal [ 500, 500, 203 ], sweeps.slices.map(&:count)
    assert_equal 1200, memories.size
    statements = statements_of { @asked = asked_for { assert_equal 4600, sweeps.call } }
    assert_equal @asked.size, @asked.uniq.size
    assert_empty Set.new(@asked) ^ (memories.product(%i[embedding tags propositions entities]) - memories.first(200).product(%i[tags]))
    assert_operator statements.map { it.scan(/\d+/).size }.max, :<, 4 * Htmseek::Memory::Sweep::SLICE
  end

  test "a memory that documents of two slices share is asked for once" do
    source = make_source(collection: @collection)
    2.times { |at| make_document(at, source:, title: "Same", text: "Same.").then { |one| without_models { Htmseek::Memory::Store.new(@collection).store(one, one.versions.last) } } }
    slices = Htmseek::Memory::Sweep.new(@collection, {}).tap { |all| each = Document.where(collection_id: @collection.id).stored.order(:id).select_map(:id); all.define_singleton_method(:slices) { each.map { |id| Document.where(id:) } } }
    assert_equal 4, asked_for { slices.call }.size
  end

  test "a step that no model answered for is asked for once, also when a later slice has the memory too" do
    source = make_source(collection: @collection)
    shared = Array.new(2) { |at| make_document(at, source:, title: "Same", text: "Same.").tap { |one| without_models { Htmseek::Memory::Store.new(@collection).store(one, one.versions.last) } } }
    node   = shared.map { it.refresh.node_id }.uniq.sole
    @collection.within { HTM::StepFailures.record([ node ], :tags, IOError.new("timeout"), attempts: 6) }
    sweeps = Htmseek::Memory::Sweep.new(@collection, {})
    sweeps.define_singleton_method(:slices) { shared.map { |one| Document.where(id: one.id) } }

    assert_equal 1, asked_for { sweeps.call }.count([ node, :tags ])
    assert_equal [ 1, 0 ], HTM.db[:htmseek_tries].where(node_id: node, step: "tags").get(%i[tries lost])
  end

  test "propositions that no robot can own fail at once and say so, and no try is counted" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      node = book("ferns").node_id
      @collection.within { HTM::EnrichmentStamp.clear(node, :propositions) }
      HTM.db[:robot_nodes].where(node_id: node).delete
      clear_enqueued_jobs

      assert_equal [ 0, [] ], [ sweep, queued_steps ]
      failure = Pipeline::Failures.new(@collection, @source.listed_documents).first(9).sole
      assert_equal [ "Propositions", true ], [ failure.step, failure.message.start_with?("No robot remembers") ]
      assert_equal 0, HTM.db[:htmseek_tries].where(node_id: node).sum(:lost).to_i
      assert book("ferns").imported_at, "nobody waits for it any more"
    end
  end

  test "a try is counted only for a job that got into the queue" do
    with_models do
      ImportNextDocumentJob.perform_now
      clear_enqueued_jobs
      HTM::StepFailures.stub(:enqueue, ->(*, **) { raise IOError, "disk full" }) { assert_raises(IOError) { sweep } }
      assert_equal 0, HTM.db[:htmseek_tries].sum(:lost).to_i
    end
  end

  test "a job that is lost again and again fails in the end, and a person can have it tried anew" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      @collection.within { HTM::EnrichmentStamp.clear(book("ferns").node_id, :tags) }
      assert_equal [ 1, 1, 1 ], 3.times.map { sweep.tap { clear_enqueued_jobs } }
      assert_equal "waiting", state_of(book("ferns"))
      assert_equal [ 0, 0 ], 2.times.map { sweep }
      failure = Pipeline::Failures.new(@collection, @source.listed_documents).first(9).sole
      assert_equal [ "Tags", "failed", true ], [ failure.step, state_of(book("ferns")), failure.message.start_with?("The job was lost") ]
      assert book("ferns").imported_at, "nobody waits for it any more"


      Pipeline::Failures.new(@collection, @source.listed_documents).retry
      clear_enqueued_jobs
      assert_equal [ 1, 1, 1, 0 ], 4.times.map { sweep.tap { clear_enqueued_jobs } }
    end
  end

  test "a kept answer that has no embedding after an hour is asked for, and shows as waiting or failed" do
    answers = Htmseek::Memory::Answers.new(@collection)
    note    = @collection.answers { Htmseek::Memory.with("Atlas Crew", namespace: @collection.answers_namespace) { |htm| without_models { htm.remember("Said so.") } } }
    with_models do
      assert_equal [ 0, { waiting: 1, failed: 0 } ], [ sweep, answers.counts ]
      HTM.db[:nodes].where(id: note, namespace: @collection.answers_namespace).update(created_at: 2.hours.ago)
      assert_equal [ 0, 1 ], [ sweep({ embedding: Set[note] }), sweep ]
      assert_equal [ [ "GenerateEmbeddingJob", note ] ], queued_steps
      clear_enqueued_jobs
      @collection.answers { HTM::StepFailures.record([ note ], :embedding, IOError.new("no server"), attempts: 6) }
      assert_equal({ waiting: 0, failed: 1 }, answers.counts)
      assert_equal 1, answers.again
      work
      assert_equal({ waiting: 0, failed: 0 }, answers.counts)
    end
  end

  test "each collection is compared with the queue as it is then" do
    make_collection
    read = 0
    QueuedSteps.stub(:all, -> { (read += 1) && {} }) { SweepJob.perform_now }
    assert_equal Collection.count, read
  end
end
