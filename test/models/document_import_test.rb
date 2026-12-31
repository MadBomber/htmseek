require "test_helper"

# On the real HTM. What the models do afterwards is in test/jobs/steps_in_the_queue_test.rb.
class DocumentImportTest < ActiveSupport::TestCase
  setup { @document = make_document("invented-1", title: "Invented", text: "An invented article.", date: "2026-01-02", facets: { "isbn" => "invented-1" }) }

  def import = without_models { DocumentImport.new(@document).call }

  test "a document becomes a memory of its collection" do
    id   = import.sole
    node = HTM.db[:nodes].first(id:)

    assert_equal [ @collection.namespace, "invented-1", Date.new(2026, 1, 2) ], [ node[:namespace], node[:metadata]["isbn"], node[:occurred_at].to_date ]
    assert_equal id, @document.node_id
    assert_equal 1, @collection.refresh.revision
  end

  test "an import that broke off goes on with the same memory" do
    Htmseek::Memory::Steps.stub(:ask, ->(_) { raise "the power went" }) { assert_raises(RuntimeError) { import } }
    begun = @document.node_id

    assert_equal [ begun ], import
    assert_equal 1, HTM.db[:nodes].where(namespace: @collection.namespace).count
  end
end
