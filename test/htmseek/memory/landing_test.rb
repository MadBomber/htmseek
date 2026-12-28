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

  def revision = @collection.refresh.revision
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
    [ note, 999_999_999 ].each { Htmseek::Memory::Landing.after_job({ "node_id" => it }) }
    assert_equal 0, revision
  end

  test "what goes wrong while looking does not spoil the step" do
    Collection.stub(:first, ->(**) { raise "odd" }) { assert_nothing_raised { Htmseek::Memory::Landing.after_job({ "node_ids" => [ 1 ] }) } }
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
end
