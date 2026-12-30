require_relative "kept_by_revision"

# Collections with documents, for the tests. What a test writes to HTM's
# database is taken back with it, as Rails does for the accounts' database.
#
# The memory of the fixture (test/fixtures/memory) is the collection
# "Down syndrome research": see MemoryFixture and #fixture_collection.
module Collections
  extend ActiveSupport::Concern

  # Jobs wait for a commit that never comes in a test that is taken back, so they
  # are told at once
  module AtOnce
    def after_commit(&) = Collections.taking_back ? yield : super
  end

  # What a document has of its own in each state, see Document::Progress
  HOW_FAR = { waiting: -> { {} }, storing: -> { { started_at: Time.current } }, failed: -> { { failed_at: Time.current } }, stored: -> { { imported_at: Time.current } } }.freeze

  class << self
    # @return [Boolean] whether what is written now is taken back
    attr_accessor :taking_back
  end

  included do
    # false: what the test writes to HTM's database stays, and is seen by other threads
    class_attribute :takes_back, default: true
  end

  # Minitest's own: setup, the test and teardown
  def run
    return super unless takes_back

    HtmseekRecord.singleton_class.prepend(AtOnce) unless HtmseekRecord.singleton_class.include?(AtOnce)
    result = nil
    HTM.db.transaction(rollback: :always, savepoint: true) do
      Collections.taking_back = true
      result = super
    end
    result
  ensure
    Collections.taking_back = false
    Htmseek::Memory.reset! # also when nothing was taken back: such a test clears up itself, and its robots are gone
    # Kept by a collection's id and revision, and the fixture gives out the same ones again, see KeptAnswersTest
    KeptByRevision.forget!
    Htmseek::Health.reset!
    Htmseek::Dataset.parts.clear if takes_back
    # The log of the crew's runs is one for the process once somebody has asked for it, and every crew
    # after that writes to it: to the file in storage/ that all workers and all runs of the checkout share
    RobotLab::Audit::Hook.event_log = nil
  end

  # @param name [String]
  # @param domain [String]
  # @return [Collection] a new one, empty
  def make_collection(name = "Collection #{SecureRandom.hex(3)}", domain: "general", public: true, **)
    Collection.create(name:, domain:, public:, **)
  end

  # The collection that the fixture's memory is
  #
  # @return [Collection]
  def fixture_collection = Collection.first(slug: MemoryFixture::SLUG) || raise("The fixture is not loaded.")

  # @param path [String] such as "/api/results"
  # @return [String] the address of that of a collection
  def at(path, collection = fixture_collection) = "/c/#{collection.slug}#{path}"

  # A source of the tests' own, from which documents come one by one
  #
  # @param token [String] what tells it from others
  # @return [Source]
  def make_source(token = "abc", collection: @collection ||= make_collection, **)
    Source.create(collection_id: collection.id, kind: "catalogue", name: "Feed #{token}", every_hours: 24,
                  where: token, **)
  end

  # A document as a reading leaves it: it waits, and the source lists it
  #
  # @param now [Symbol] :waiting, :storing, :failed or, without a memory, :stored
  # @param key [String, Integer]
  # @param source [Source, nil] nil: no source has it
  # @return [Document]
  def make_document(key, source: @source ||= make_source, collection: source&.collection || @collection, title: "Article #{key}", text: "About #{key}.", now: :waiting, **)
    document = Document.create(collection_id: collection.id, kind: "catalogue", key: key.to_s, title:, **)
    version  = Version.receive(document, text)
    version.current! if now == :stored
    document.update(HOW_FAR.fetch(now).call)
    Listing.note(source.id, { document.id => nil }) if source
    document
  end

  # What a test of a plugin's endpoint does to the documents of its collection, without naming how the core keeps them

  # @return [Array<Integer>] its documents, by number
  def document_ids(collection) = Document.where(collection_id: collection.id).select_order_map(:id)

  # The text of the document is no longer its current one, as after a newer one was read
  def outdate(document) = HTM.db[:htmseek_versions].where(document_id: document.id).update(current: false)

  # @param title [String] of the document that somebody forgets
  def forget_document(collection, title) = Htmseek::Memory::Store.new(collection).forget(Document.first(collection_id: collection.id, title:), by: "me@example.org")

  # @param people [Array<Hash>] who the document says made it, from now on
  def name_people(id, people) = Document.where(id:).update(details: Sequel.pg_jsonb("people" => people))

  # What was asked of HTM before is asked again
  def forget_recalls = Htmseek::Memory.forget_recalls

  # What was worked out of the collections is worked out again
  def forget_answers = Htmseek::ResultSet::Asking.reset!

  # @yield with a failure for whoever reads a whole collection into the process
  def without_datasets(&block)
    Htmseek::Dataset.stub(:part, ->(*) { flunk "It reads a dataset." }) do
      Htmseek::Dataset.stub(:for, ->(*) { flunk "It reads the collection." }, &block)
    end
  end

  # A document that is in the memory. The numbers of documents run far ahead of
  # those of memories, so that a mix-up of the two is seen.
  #
  # @return [Document]
  def remember_document(key, **)
    HTM.db.run("SELECT setval('htmseek_documents_id_seq', greatest(nextval('htmseek_documents_id_seq'), 5000000))")
    document = make_document(key, **)
    without_models { Htmseek::Memory::Store.new(document.collection).store(document, document.versions.last) }
    finish_steps(document)
  end

  # @return [String, nil] one of Pipeline::STATES; nil: it was forgotten
  def state_of(document) = Pipeline.new(document.collection).states(Document.where(id: document.id))[document.id]

  # Leaves behind what every step of the models would, and that the last one was told
  #
  # @return [Document]
  def finish_steps(document)
    document.stored!
    document.collection.within do
      ids = document.node_ids
      HTM.db[:nodes].where(id: ids, embedding: nil).update(embedding: "{1:1}/2000") # of the namespace
      Htmseek::Memory::Steps::ALL.without(:embedding, :relationships).each { HTM::EnrichmentStamp.mark(ids, it) }
      Htmseek::Memory::Relations.known(HTM::Models::Node.where(id: ids).select(:id))
    end
    document.update(imported_at: Time.current).refresh
  end

  # Nothing that is remembered asks a model for more
  def without_models(&)
    HTM::JobAdapter.stub(:enqueue, nil) { HTM::JobAdapter.stub(:enqueue_parallel, nil, &) }
  end
end
