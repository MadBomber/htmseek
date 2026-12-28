require "test_helper"
require "support/scripted_models"
require "support/shelves"

# While a model does not answer, nothing new is begun
class BreakersTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  BREAKERS = Htmseek::Memory::Breakers

  setup do
    @source = attach_shelf
    put(**(1..7).to_h { [ :"plant#{it}", "Plant number #{it}." ] })
    @source.add_reading({}).take(@source.reader.list)
  end

  def waiting = Document.waiting.where(collection_id: @collection.id).count

  test "a breaker that opened holds the queue and no document is taken; after a while one at a time is, until it closes" do
    with_models(broken: { tag_extractor: Errno::ECONNREFUSED.new("no server") }) do
      assert_equal [ nil, true ], [ BREAKERS.trouble, BREAKERS.quiet? ]
      5.times { @collection.within { HTM::TagService.circuit_breaker.call { raise Errno::ECONNREFUSED } } rescue nil }
      assert_equal "The model for tags does not answer", BREAKERS.trouble
      ImportNextDocumentJob.perform_now
      assert_equal 7, waiting

      travel 2.minutes
      assert_equal [ nil, false ], [ BREAKERS.trouble, BREAKERS.quiet? ]
      ImportNextDocumentJob.perform_now
      assert_equal 6, waiting
      assert_no_enqueued_jobs only: ImportNextDocumentJob

      reset_breakers
      ImportNextDocumentJob.perform_now
      assert_equal 0, waiting
    end
  end

  test "it is noticed after the job that opened it" do
    with_models(broken: { tag_extractor: Errno::ECONNREFUSED.new("no server") }) do
      ImportNextDocumentJob.perform_now
      work
      assert_equal [ "The model for tags does not answer", true, true ], [ ImportQueue.current.trouble, ImportQueue.current.held?, ImportQueue.steps.paused? ]
    end
  end
end
