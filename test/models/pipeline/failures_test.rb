require "test_helper"
require "support/queue_rows"

class PipelineFailuresTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include QueueRows

  setup do
    @tags     = failed_document("a")
    @more     = failed_document("b", error: IOError.new("away"))
    @entities = failed_document("c", step: :entities, error: IOError.new("gone"))
    @unstored = make_document("d", now: :failed, error: "Timeout::Error: no: answer")
  end

  def failed = Pipeline::Failures.new(@collection, @collection.documents_dataset)
  def rows(some) = some.latest(9).map { [ it.document.id, it.name, it.error, it.message ] }

  test "all kinds of failed are alike, and counted by their error" do
    assert_equal [ [ @tags.id, "tags", "HTM::TagError", "odd reply" ], [ @more.id, "tags", "IOError", "away" ], [ @entities.id, "entities", "IOError", "gone" ],
                   [ @unstored.id, "store", "Timeout::Error", "no: answer" ] ], rows(failed).sort_by(&:first)
    assert_equal [ [ "IOError", 2, %w[Entities Tags] ], [ "HTM::TagError", 1, %w[Tags] ], [ "Timeout::Error", 1, %w[Stored] ] ], failed.by_error.map { [ it.error, it.count, it.steps ] }
    assert_equal [ 4, 4 ], [ failed.count, failed.size ]
  end

  test "an error without a class, and one of an enricher" do
    @unstored.update(error: "It was odd: very")
    Enrichment.create(document_id: @tags.id, enricher: "affiliations", state: "failed", error: "Net::ReadTimeout: slow")
    assert_equal [ "Error", "It was odd: very" ], failed.where(step: "store").latest(1).sole.then { [ it.error, it.message ] }

    of_plugin = Struct.new(:about).new(Htmseek::EnricherInfo.new(name: "affiliations", title: "Affiliations", description: "Where the authors work"))
    Htmseek::Enriching.stub(:all, [ of_plugin ]) do
      assert_equal [ [ "Affiliations", "Net::ReadTimeout", "slow" ] ], failed.where(step: "enricher:affiliations").latest(9).map { [ it.step, it.error, it.message ] }
    end
  end

  test "it is narrowed down to a step, an error and a document" do
    assert_equal [ @tags.id, @more.id ], rows(failed.where(step: "tags")).map(&:first).sort
    assert_equal [ @more.id ], rows(failed.where(step: "tags").where(error: "IOError")).map(&:first)
    assert_equal [ @entities.id ], rows(failed.where(document: @entities.id)).map(&:first)
    assert_equal [ 0, 0, [] ], failed.where(error: "Nothing").then { [ it.count, it.size, it.latest(9) ] }
  end

  test "what is narrowed down is tried again alone" do
    HTM::StepFailures.stub(:enqueue, true) { assert_equal 1, failed.where(step: "tags", document: @tags.id).retry }
    assert_equal [ @more.id, @entities.id, @unstored.id ], rows(failed).map(&:first).sort
    assert_equal 1, failed.where(step: "store").retry
    assert_equal "waiting", state_of(@unstored.refresh)
    assert_equal [ @more.id, @entities.id ], rows(failed).map(&:first).sort
  end

  test "a memory that two documents share failed once" do
    twin = make_document("e", now: :stored)
    Piece.create(version_id: twin.current_version.id, node_id: @tags.node_id, position: 0)
    assert_equal [ 2, 1, 1 ], failed.where(error: "HTM::TagError").then { [ it.count, it.size, it.latest(9).size ] }
    assert_equal [ [ @tags.id, twin.id ] ], Pipeline::Memories.owners([ @tags.node_id ]).values.map(&:sort)
  end
end
