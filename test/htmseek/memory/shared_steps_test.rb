require "test_helper"
require "support/scripted_models"
require "support/shelves"

# Two documents with the same words are one memory, which HTM knows as the first one's
# (Htmseek::Memory::Holding). Its steps are those of both, whichever is forgotten or comes back.
class SharedStepsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  KEYS = %w[ferns twin].freeze

  setup do
    @source = attach_shelf
    KEYS.each { Htmseek::Shelf.items("main")[it] = { title: "Ferns", text: "Ferns like damp shade." } }
    @source.add_reading({}).take(@source.reader.list)
  end

  def both     = KEYS.map { book(it) }
  def store    = Htmseek::Memory::Store.new(@collection)
  def forget   = store.forget(book("ferns"), by: "ann@example.org")
  def restore  = store.restore(book("ferns"))
  def sweep    = Htmseek::Memory::Sweep.new(@collection, {}).call
  def node     = book("twin").node_id
  def holder   = HTM.db[:nodes].where(id: node, namespace: @collection.namespace).get(Sequel.lit("(metadata ->> 'document_id')::bigint"))
  def states   = both.map { state_of(it) }
  def told     = both.map { !it.imported_at.nil? }

  def import
    2.times { ImportNextDocumentJob.perform_now }
    assert_equal book("ferns").node_ids, book("twin").node_ids
  end

  test "what was done stays done when the memory goes to the other document and comes back" do
    with_models do
      import
      work
      calls = asked.size
      forget
      assert_equal [ book("twin").id, "done", 0 ], [ holder, state_of(book("twin")), sweep ]
      restore
      assert_equal [ book("ferns").id, %w[done done], [ true, true ], 0 ], [ holder, states, told, sweep ]
      work
      assert_equal calls, asked.size, "no model is asked again"
    end
  end

  test "steps that wait are done and told, although the memory went to the other meanwhile" do
    with_models do
      import
      forget
      work
      assert_equal [ "done", true ], [ state_of(book("twin")), told.last ]
      restore
      work
      assert_equal [ %w[done done], [ true, true ], 0 ], [ states, told, sweep ]
    end
  end

  test "a step that failed while one of them was forgotten waits for both once that is restored" do
    with_models(broken: { tag_extractor: HTM::ValidationError.new("odd") }) do
      import
      forget
      work
      assert_equal "failed", state_of(book("twin"))
    end
    with_models do
      restore
      assert_equal [ %w[waiting waiting], [ false, false ] ], [ states, told ]
      work
      assert_equal [ %w[done done], [ true, true ] ], [ states, told ]
    end
  end

  test "relations that are looked for while the memory changes hands count for both" do
    with_models do
      import
      hands  = [ -> { forget && restore } ] # once: each time the relations are asked for again
      relate = HTM::Jobs::GenerateRelationshipsJob.method(:relate)
      HTM::Jobs::GenerateRelationshipsJob.stub(:relate, ->(*args, **more) { hands.pop&.call; relate.call(*args, **more) }) { work }
      work
      assert_equal [ %w[done done], [ true, true ], 0 ], [ states, told, sweep ]
    end
  end

  test "a lost step is found for the one that is left" do
    with_models do
      import
      clear_enqueued_jobs
      store.discard(Document.where(id: book("ferns").id))
      assert_operator sweep, :>, 0
      work
      assert_equal [ "done", book("twin").id ], [ state_of(book("twin")), holder ]
    end
  end
end
