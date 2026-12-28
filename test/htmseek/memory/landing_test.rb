require "test_helper"
require "support/scripted_models"
require "support/shelves"

# When it is said that a collection's memory is another now
class LandingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  setup do
    @source = attach_shelf
    put(ferns: "Ferns like shade.")
    @source.add_reading({}).take(@source.reader.list)
  end

  # As it is once the changes of the last seconds are told as well
  def revision = travel(1.minute) { @collection.refresh.revision }
  def landed? = !book("ferns").imported_at.nil?

  test "it is said when a document is stored, and once more when its last step is done" do
    with_models do
      ImportNextDocumentJob.perform_now
      assert_equal [ 1, false ], [ revision, landed? ]
      work
      assert_equal [ 2, true ], [ revision, landed? ]
      ImportNextDocumentJob.perform_now
      Htmseek::Memory::Landing.new(@collection).all
      assert_equal 2, revision
    end
  end

  test "a step that failed for good is not waited for" do
    with_models(broken: { entity_extractor: HTM::ValidationError.new("no") }) do
      ImportNextDocumentJob.perform_now
      work
      assert_equal [ 2, true ], [ revision, landed? ]
    end
  end

  test "steps that a person has done again are told once they are done" do
    with_models(broken: { entity_extractor: HTM::ValidationError.new("no such model"), tag_extractor: HTM::ValidationError.new("no such model") }) do
      ImportNextDocumentJob.perform_now
      work
    end
    was = revision
    with_models do
      Pipeline::Failures.new(@collection, @source.listed_documents).retry
      assert_not landed?
      work
      assert_equal [ was + 1, true ], [ revision, landed? ]
    end
  end

  test "steps that the sweep asks for are told, also of a document that had come to its end" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      was = revision
      @collection.within { HTM::EnrichmentStamp.clear(book("ferns").node_id, :tags) }
      Htmseek::Memory::Sweep.new(@collection, {}).call
      assert_not landed?
      work
      assert_equal [ was + 1, true ], [ revision, landed? ]
    end
  end

  test "a document that is restored after it had come to its end is told when its new steps are done" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      store = Htmseek::Memory::Store.new(@collection)
      store.forget(book("ferns"), by: "ann@example.org")
      HTM.db[:nodes].where(id: book("ferns").node_ids).update(embedding: nil)
      store.restore(book("ferns"))
      was = revision
      assert_not landed?
      work
      assert_equal [ was + 1, true ], [ revision, landed? ]
    end
  end

  test "a piece that failed does not hide that others wait" do
    Htmseek::Settings.set("core", "whole_up_to", 1000, by: "ann@example.org")
    put(ferns: (1..6).map { |n| "# Part #{n}\n\n#{"Ferns like shade number #{n}. " * 30}" }.join("\n\n"))
    @source.add_reading({}).take(@source.reader.list)
    with_models do
      ImportNextDocumentJob.perform_now
      was = revision
      ids = book("ferns").node_ids
      assert_operator ids.size, :>, 1
      do_step(waiting_steps.find { it["arguments"].first.end_with?("EntitiesJob") })
      @collection.within { HTM::EnrichmentStamp.clear(ids.first, :entities) && HTM::StepFailures.record([ ids.first ], :entities, HTM::EntityError.new("odd")) }
      others = waiting_steps.select { it["arguments"].first.end_with?("EntitiesJob") }
      (waiting_steps - others).each { do_step(it) }
      do_step(waiting_steps.find { !others.include?(it) }) while waiting_steps.any? { !others.include?(it) }
      assert_equal [ "failed", false, was ], [ state_of(book("ferns")), landed?, revision ]
      work
      assert_equal [ "failed", true, was + 1 ], [ state_of(book("ferns")), landed?, revision ]
    end
  end

  test "a document is told after its relations, which come last" do
    put(moss: "Moss likes shade.")
    @source.add_reading({}).take(@source.reader.list)
    with_models do
      2.times { ImportNextDocumentJob.perform_now }
      relations = ->(job) { job["arguments"].first.end_with?("RelationshipsJob") }
      while (job = waiting_steps.find { !relations.call(it) }) do do_step(job) end
      assert_equal [ false, "waiting" ], [ landed?, state_of(book("ferns")) ]
      work
      assert_equal [ true, "done" ], [ landed?, state_of(book("ferns")) ]
    end
  end

  test "a new text is told anew" do
    with_models do
      2.times do
        before = revision
        ImportNextDocumentJob.perform_now
        assert_equal [ before + 1, false ], [ revision, landed? ]
        work
        assert_equal [ before + 2, true ], [ revision, landed? ]
        put(ferns: "Ferns like damp shade.")
        @source.add_reading({}).take(@source.reader.list)
      end
    end
  end

  test "what the robots note down, and what is gone, tells nobody" do
    note = @collection.answers { Htmseek::Memory.with("Atlas Crew", namespace: @collection.answers_namespace) { |htm| without_models { htm.remember("Said so.") } } }
    [ note, 999_999_999 ].each { Htmseek::Memory::Landing.after_job([ it ]) }
    assert_equal 0, revision
  end

  test "what goes wrong while looking does not spoil the step" do
    Collection.stub(:first, ->(**) { raise "odd" }) { assert_nothing_raised { Htmseek::Memory::Steps.look_after([ 1 ]) } }
  end

  test "relations that were asked for while the document was forgotten are looked for once it is restored" do
    with_models do
      ImportNextDocumentJob.perform_now
      relations = ->(job) { job["arguments"].first.end_with?("RelationshipsJob") }
      while (job = waiting_steps.find { !relations.call(it) }) do do_step(job) end
      store = Htmseek::Memory::Store.new(@collection)
      store.forget(book("ferns"), by: "ann@example.org")
      work
      store.restore(book("ferns"))
      assert_equal [ false, "waiting" ], [ landed?, state_of(book("ferns")) ]
      assert_equal [ "GenerateRelationshipsJob" ], queued_steps.map(&:first).uniq
      work
      assert_equal [ true, "done" ], [ landed?, state_of(book("ferns")) ]
    end
  end

  test "a document that is restored gets the steps of its propositions as well" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      store = Htmseek::Memory::Store.new(@collection)
      made  = @collection.within { HTM::Models::NodeLink.proposition_ids.select_map(:from_node_id) }
      assert_not_empty made
      store.forget(book("ferns"), by: "ann@example.org")
      HTM.db[:nodes].where(id: made).update(embedding: nil)
      store.restore(book("ferns"))
      assert_equal made.map { [ "GenerateEmbeddingJob", it ] }, queued_steps
      assert_not landed?
    end
  end

  test "a document that had come to its end is waited for when relations are asked for once more" do
    with_models do
      ImportNextDocumentJob.perform_now
      work
      was = revision
      @collection.within { HTM::JobAdapter.enqueue(HTM::Jobs::GenerateRelationshipsJob, node_id: book("ferns").node_id) }
      assert_not landed?
      work
      assert_equal [ was + 1, true ], [ revision, landed? ]
    end
  end

  test "a document is waited for though it came to its end just before the lock was free" do
    with_models { ImportNextDocumentJob.perform_now }
    ends  = -> { Document.where(id: book("ferns").id).update(imported_at: Time.now) }
    waits = false
    store = Object.new.tap { |one| one.define_singleton_method(:alone) { |&change| (waits = ends.call) && change.call } }
    Htmseek::Memory::Store.stub(:new, store) { Htmseek::Memory::Landing.new(@collection).await(book("ferns").node_ids) }
    assert_equal [ 1, false ], [ waits, landed? ]
  end

  test "a document that is restored gets the steps it had not yet" do
    with_models do
      ImportNextDocumentJob.perform_now
      store = Htmseek::Memory::Store.new(@collection)
      store.forget(book("ferns"), by: "ann@example.org")
      work
      store.restore(book("ferns"))
      assert_equal 4, queued_steps.size
      work
      assert_equal "done", state_of(book("ferns"))
    end
  end

  test "what a caretaker has rewritten is waited for, and told once its last step is done" do
    put(moss: "Moss likes shade.")
    @source.add_reading({}).take(@source.reader.list)
    with_models do
      2.times { ImportNextDocumentJob.perform_now }
      work
      merge = -> { @collection.within { HTM::Robots::Actions.merge_nodes(keep_id: book("ferns").node_id, drop_ids: [ book("moss").node_id ], content: "Ferns and moss like shade.") } }
      HTM.db.stub(:after_commit, ->(**, &act) { act.call }) { merge.call }
      assert_equal [ %w[GenerateEmbeddingJob GenerateTagsJob], false ], [ queued_steps.map(&:first), landed? ]
      work
      assert_not landed?, "HTM asks for two of the steps only"
      was = revision
      Htmseek::Memory::Sweep.new(@collection, {}).call
      work
      assert_equal [ true, "done" ], [ landed?, state_of(book("ferns")) ]
      assert_operator revision, :>, was
    end
  end
end
