require "test_helper"
require "support/scripted_models"
require "support/shelves"
require "support/first_pipeline"

# How far documents are, as it is worked out from what the steps left behind
class PipelineTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  setup do
    @collection = make_collection("Beds", domain: "garden")
    @source     = attach_shelf
  end

  def pipeline = Pipeline.new(@collection)
  def tally(steps = pipeline.steps) = steps.to_h { [ it.name, [ it.waiting, it.done, it.failed ] ] }
  def fail_step(key, step, error = HTM::TagError.new("no tags")) = @collection.within { HTM::StepFailures.record([ book(key).node_id ], step, error) }

  # Reads the shelf and stores what is new; the steps wait
  def fill(**)
    put(**)
    @source.add_reading({}).take(@source.reader.list)
    ImportNextDocumentJob.perform_now
  end

  test "each step is counted by how many documents wait, are done and failed" do
    with_models do
      fill(ferns: "Shade.", hostas: "Slugs.")
      assert_equal({ "store" => [ 0, 2, 0 ], "embedding" => [ 2, 0, 0 ], "tags" => [ 2, 0, 0 ], "propositions" => [ 2, 0, 0 ], "entities" => [ 2, 0, 0 ] }, tally.first(5).to_h)
      assert_equal({ "waiting" => 2, "done" => 0, "failed" => 0 }, pipeline.counts)

      work
      assert_equal [ [ 0, 2, 0 ] ] * 5, tally.values.first(5)
      assert_equal({ "waiting" => 0, "done" => 2, "failed" => 0 }, pipeline.counts)
    end
  end

  test "what is not stored yet has not come to the later steps, and what was forgotten is counted nowhere" do
    with_models do
      put(ferns: "Shade.")
      @source.add_reading({}).take(@source.reader.list)
      assert_equal [ [ 1, 0, 0 ], *[ [ 0, 0, 0 ] ] * 4 ], tally.values.first(5)

      book("ferns").update(forgotten_at: Time.current, forgotten_by: "ann@example.org")
      assert_equal [ 0, 0, 0 ], tally["store"]
    end
  end

  test "a document waits at the embedding until its propositions have theirs, and with these alone at no other step" do
    with_models do
      fill(ferns: "Shade.")
      work
      made = @collection.within { HTM::Models::Node.extracted_propositions.select_map(:id) }
      assert_equal 1, made.size
      HTM.db[:nodes].where(id: made, namespace: @collection.namespace).update(embedding: nil, metadata: "{}")

      assert_equal [ [ 0, 1, 0 ], [ 1, 0, 0 ], *[ [ 0, 1, 0 ] ] * 3 ], tally.values.first(5)
    end
  end

  test "an enricher is a step beside those of HTM, for the kinds it is for, and holds no document up until it fails" do
    fill_done = -> { put(ferns: "Shade.") && read }
    fill_done.call
    assert_equal [ 1, 0, 0 ], tally["enricher:watering"]
    assert_equal "done", state_of(book("ferns"))

    Enrichment.create(document_id: book("ferns").id, enricher: "watering", state: "failed", error: "dry")
    assert_equal [ [ 0, 0, 1 ], "failed" ], [ tally["enricher:watering"], state_of(book("ferns")) ]
  end

  test "a new text makes the document wait again, whatever the old one came to" do
    with_models do
      fill(ferns: "Shade.")
      work
      fail_step("ferns", :tags)
      put(ferns: "Damp shade.")
      @source.add_reading({}).take(@source.reader.list)
      assert_equal "waiting", state_of(book("ferns"))
    end
  end

  test "each source has the counts of its own documents, and one that two list is counted with both" do
    one, two = make_source("a"), make_source("b")
    shared   = make_document(1, source: one, now: :stored)
    make_document(2, source: two)
    Listing.note(two.id, { shared.id => nil })

    assert_equal({ one.id => [ 0, 1 ], two.id => [ 1, 1 ] }, pipeline.counts_by_source.transform_values { it.values_at("waiting", "done") })
    assert_equal [ 1, 1, 0 ], tally(pipeline.steps_by_source[two.id])["store"]
    assert_equal({ "waiting" => 1, "done" => 1, "failed" => 0 }, pipeline.counts)
  end

  test "a failed step says why, and is done again with HTM's own means" do
    with_models(broken: { tag_extractor: HTM::ValidationError.new("cannot be tagged") }) do
      fill(ferns: "Shade.", hostas: "Slugs.")
      work
      failures = Pipeline::Failures.new(@collection, @source.listed_documents)
      assert_equal [ 2, [ [ "Ferns", "Tags", "Tag extraction failed: cannot be tagged" ] ] ], [ failures.count, failures.first(1).map { [ it.document.title, it.step, it.message ] } ]
      assert_equal "failed", state_of(book("ferns"))
    end
    with_models do
      clear_enqueued_jobs
      assert_equal 2, Pipeline::Failures.new(@collection, @source.listed_documents).retry
      assert_equal [ "waiting", %w[GenerateTagsJob GenerateTagsJob] ], [ state_of(book("ferns")), queued_steps.map(&:first) ]
      work
      assert_equal "done", state_of(book("ferns"))
    end
  end

  test "failures of storing and of enrichers are told and tried again as well" do
    make_document("moss", now: :failed, error: "too long")
    put(ferns: "Shade.")
    read
    Enrichment.create(document_id: book("ferns").id, enricher: "watering", state: "failed", attempts: 3, error: "dry")
    failures = Pipeline::Failures.new(@collection, @collection.documents_dataset)

    assert_equal [ [ "Stored", "too long" ], [ "Watering", "dry" ] ], failures.first(9).map { [ it.step, it.message ] }
    failures.retry
    assert_equal [ 0, "waiting" ], [ pipeline.failed(@collection.documents_dataset).size, Enrichment.first(document_id: book("ferns").id).state ]
    [ ImportNextDocumentJob, FindEnrichingJob ].each { assert_enqueued_with(job: it) }
  end

  # A document in every state, one that two sources have, and propositions that wait, failed and have no relations
  def fill_with_everything
    fill(ferns: "Shade.", hostas: "Slugs.", moss: "Rain.", sage: "Sun.", fir: "Cold.")
    work
    Listing.note(attach_shelf(where: "second").id, { book("ferns").id => nil })
    make_document("ivy", now: :failed)
    make_document("oak", now: :storing)
    propositions = @collection.within { HTM::Models::Node.extracted_propositions.order(:id).select_map(:id) }
    HTM.db[:nodes].where(id: propositions.first(2), namespace: @collection.namespace).update(embedding: nil)
    @collection.within { HTM::StepFailures.record([ propositions.first ], :embedding, HTM::EmbeddingError.new("too long")) }
    HTM.db[:htmseek_relations].where(node_id: propositions[3]).delete
    @collection.within { HTM::EnrichmentStamp.clear(book("sage").node_id, :tags) }
    fail_step("sage", :tags)
    Enrichment.create(document_id: book("moss").id, enricher: "watering", state: "failed", error: "dry")
  end

  test "the numbers are those of the queries that were there first, and take one statement" do
    with_models { fill_with_everything }
    first      = FirstPipeline.answers(@collection)
    report     = Pipeline::Report.new(@collection)
    statements = statements_of { [ report.counts, report.steps, report.counts_by_source, report.steps_by_source ] }

    assert_equal 1, statements.grep(/MATERIALIZED/).size
    assert_empty statements.grep(/step_failures/).grep_v(/MATERIALIZED/)
    assert_equal first[:whole], report.instance_variable_get(:@pipeline).send(:counted)[nil].except(:source_id)
    assert_equal first[:by_source], report.instance_variable_get(:@pipeline).send(:counted).except(nil)
    assert_equal %w[done failed waiting], report.counts.select { |_, count| count.positive? }.keys.sort
    assert_equal 2, report.steps_by_source.size
  end

  # @return [Array<String>] what the block asks HTM's database
  def statements_of
    log = StringIO.new
    HTM.db.loggers << (logger = Logger.new(log))
    yield
    log.string.lines
  ensure
    HTM.db.loggers.delete(logger)
  end
end
