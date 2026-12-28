require "test_helper"

# The parts of PubmedImport on their own
class PubmedImportPartsTest < ActiveSupport::TestCase
  def config
    HTM.config
  end

  test "prepare! sets HTM to do every step at once" do
    was = [ config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode ]

    PubmedImport.prepare!
    assert_equal [ :inline, true, true, :inherit ], [ config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode ]
  ensure
    config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode = was
  end

  test "check_models! asks for the model that reads entities" do
    asked = nil
    model = Object.new.tap { |one| one.define_singleton_method(:check!) { |setting:| asked = setting } }
    made  = ->(name:, provider:) { assert_equal [ config.entity.model, config.entity.provider.to_sym ], [ name, provider ] and model }

    Htmseek::Crew::Model.stub(:new, made) { PubmedImport.check_models! }
    assert_equal "config/models.yml", asked
  end

  def in_memory
    HTM::Jobs::Runner.connect!
    HTM.db.transaction(rollback: :always, savepoint: true) { yield }
  end

  def node(**row)
    HTM.db[:nodes].insert(content: "n", content_hash: SecureRandom.hex(32), occurred_at: Time.now, namespace: HTM::Namespace.home, **row)
  end

  test "a memory without stamps misses every step, and one that is gone misses none" do
    in_memory do
      id = node
      assert_equal PubmedImport::STEPS.keys, PubmedImport.new(nil).missing(id)

      HTM::EnrichmentStamp.mark(id, :tags)
      assert_equal %i[embedding propositions entities], PubmedImport.new(nil).missing(id)

      HTM.db[:nodes].where(id: id).update(deleted_at: Time.now)
      assert_empty PubmedImport.new(nil).missing(id)
    end
  end

  test "the memory of an article is found by its number, unless it was deleted or is another's" do
    in_memory do
      pmid     = "parts-#{SecureRandom.hex(4)}"
      metadata = Sequel.pg_jsonb({ "source" => "pubmed", "pmid" => pmid })
      stored   = -> { PubmedImport.new(Article.new(pmid: pmid)).send(:stored) }

      node(metadata: metadata, deleted_at: Time.now)
      node(metadata: metadata, namespace: "elsewhere")
      assert_nil stored.call
      id = node(metadata: metadata)
      assert_equal id, stored.call
    end
  end
end
