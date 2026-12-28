require "test_helper"

# The parts of DocumentImport on their own
class DocumentImportPartsTest < ActiveSupport::TestCase
  def config
    HTM.config
  end

  test "prepare! sets HTM to do every step at once" do
    was = [ config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode ]

    DocumentImport.prepare!
    assert_equal [ :inline, true, true, :inherit ], [ config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode ]
  ensure
    config.job.backend, config.entity.enabled, config.proposition.enabled, config.proposition.tag_mode = was
  end

  test "check_models! asks for the model that reads entities" do
    asked = nil
    model = Object.new.tap { |one| one.define_singleton_method(:check!) { |setting:| asked = setting } }
    made  = ->(name:, provider:) { assert_equal [ config.entity.model, config.entity.provider.to_sym ], [ name, provider ] and model }

    Htmseek::Crew::Model.stub(:new, made) { DocumentImport.check_models! }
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
      assert_equal DocumentImport::STEPS.keys, DocumentImport.missing(id)

      HTM::EnrichmentStamp.mark(id, :tags)
      assert_equal %i[embedding propositions entities], DocumentImport.missing(id)

      HTM.db[:nodes].where(id: id).update(deleted_at: Time.now)
      assert_empty DocumentImport.missing(id)
    end
  end
end
