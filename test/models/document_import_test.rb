require "test_helper"

# On the real HTM, with stand-ins for its models
class DocumentImportTest < ActiveSupport::TestCase
  # Stamps a node as the real step would. +broken+ steps log and go on, as HTM's jobs do.
  def steps(broken: [])
    DocumentImport::STEPS.keys.index_with do |step|
      work = ->(node_id:, **) { HTM::EnrichmentStamp.mark(node_id, step) unless broken.include?(step) }
      Module.new { define_singleton_method(:perform, &work) }
    end
  end

  def import(document, **)
    stand_ins = steps(**)
    original  = DocumentImport::STEPS
    silence_warnings { DocumentImport.const_set(:STEPS, stand_ins.freeze) }
    without_models { DocumentImport.new(document).call }
  ensure
    silence_warnings { DocumentImport.const_set(:STEPS, original) }
  end

  setup do
    HTM::Jobs::Runner.connect!
    @document = make_document("invented-1", title: "Invented", text: "An invented article.", date: "2026-01-02", facets: { "pmid" => "invented-1" })
  end

  test "a document becomes a memory of its collection with every step done" do
    id   = import(@document).sole
    node = HTM.db[:nodes].first(id:)

    assert_equal [ @collection.namespace, "invented-1", Date.new(2026, 1, 2) ], [ node[:namespace], node[:metadata]["pmid"], node[:occurred_at].to_date ]
    assert_equal id, @document.node_id
    assert_equal 2, @collection.refresh.revision, "once when it was stored, once when it was finished"
  end

  test "an import that broke off goes on with the same memory" do
    error = assert_raises(DocumentImport::Unfinished) { import(@document, broken: %i[tags]) }
    assert_equal "Not finished: tags", error.message
    begun = @document.node_id

    assert_equal [ begun ], import(@document)
    assert_equal 1, HTM.db[:nodes].where(namespace: @collection.namespace).count
  end
end
