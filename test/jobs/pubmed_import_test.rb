require "test_helper"

# On the real HTM, with stand-ins for its models, in a transaction that is rolled back
class PubmedImportTest < ActiveSupport::TestCase
  # Stamps a node as the real step would. +broken+ steps log and go on, as HTM's jobs do.
  def steps(broken: [])
    PubmedImport::STEPS.keys.index_with do |step|
      work = ->(node_id:, **) { HTM::EnrichmentStamp.mark(node_id, step) unless broken.include?(step) }
      Module.new { define_singleton_method(:perform, &work) }
    end
  end

  def import(article, **)
    stand_ins = steps(**)
    original  = PubmedImport::STEPS
    silence_warnings { PubmedImport.const_set(:STEPS, stand_ins.freeze) }
    HTM::JobAdapter.stub(:enqueue, nil) { HTM::JobAdapter.stub(:enqueue_parallel, nil) { PubmedImport.new(article).call } }
  ensure
    silence_warnings { PubmedImport.const_set(:STEPS, original) }
  end

  def in_memory
    HTM::Jobs::Runner.connect!
    HTM.db.transaction(rollback: :always) { yield }
  rescue Sequel::DatabaseConnectionError
    skip "pubmed_atlas_test is not there"
  end

  def article = @article ||= Article.create!(pmid: "invented-1", title: "Invented", content: "An invented article.", metadata: { source: "pubmed", pmid: "invented-1" }, published_on: "2026-01-02")

  test "an article becomes a memory with every step done" do
    in_memory do
      id   = import(article)
      node = HTM::Models::Node[id]
      assert_equal [ "invented-1", Date.new(2026, 1, 2) ], [ node.metadata["pmid"], node.occurred_at.to_date ]
      assert_equal id, article.node_id
    end
  end

  test "an import that broke off goes on with the same memory" do
    in_memory do
      error = assert_raises(PubmedImport::Unfinished) { import(article, broken: %i[tags]) }
      assert_equal "Not finished: tags", error.message
      begun = article.node_id
      assert_equal begun, import(article)
      assert_equal 1, HTM.db[:nodes].where(Sequel.lit("metadata->>'pmid' = 'invented-1'")).count
    end
  end
end
