require "json"

# The filled memory the tests read: a few dozen real articles with all that HTM
# made of them, as one file for each table in test/fixtures/memory: a line with
# the names of the columns, then a line for each row.
# README.md there says how it is loaded and how it was made (MemorySlice).
#
# A memory that holds anything else is never touched: it may be somebody's copy
# of real data.
class MemoryFixture
  FOLDER = File.expand_path("../fixtures/memory", __dir__)
  # The collection that the memory is
  SLUG = "down-syndrome-research"
  # Its domain, where the one it was read with is not installed
  INSTEAD = %w[ward general].freeze
  # In the order they can be filled
  TABLES = %w[robots vocabulary_terms authority_records nodes entities entity_identifiers entity_aliases tags
              node_tags node_entities node_links node_relationships robot_nodes recall_logs
              htmseek_collections htmseek_documents htmseek_versions htmseek_pieces htmseek_enrichments].freeze
  # When the tests that depend on the time take place: after everything in the fixture
  NOW = Time.utc(2027, 1, 1, 12)
  # HTM's column for embeddings
  WIDTH = 2000

  # It is no database for tests, whatever it holds
  class Refused < StandardError; end
  # The database holds something else
  class Foreign < Refused; end

  class << self
    # @param numbers [Array<Integer>] from -127 to 127
    def pack(numbers) = [ numbers.pack("c*") ].pack("m0")

    # Loads it for the rake task, which ends when it is refused
    #
    # @return [String] what to tell
    def task(replace: false)
      "Loaded the fixture: #{new.load!(replace:).rows(:nodes).size} memories."
    rescue Refused => e
      abort e.message
    end

    # @param text [String] see .pack
    # @return [String] a sparsevec, whose cosines are what they were
    def unpack(text)
      pairs = text.unpack1("m0").unpack("c*").each_with_index.filter_map { |number, at| "#{at + 1}:#{number}" unless number.zero? }
      "{#{pairs.join(",")}}/#{WIDTH}"
    end
  end

  # @param db [Sequel::Database] HTM's
  def initialize(db = HTM.db, folder: FOLDER)
    @db     = db
    @folder = folder
  end

  # @return [Array<Hash>] a table's rows as they are stored
  def rows(table)
    @rows ||= {}
    @rows[table.to_s] ||= File.foreach(File.join(@folder, "#{table}.jsonl")).map { JSON.parse(it) }.then { |columns, *lines| lines.map { columns.zip(it).to_h } }
  end

  # @return [Boolean] whether nothing is lost when the fixture is loaded:
  #   the memory is empty, or has nodes of the fixture only
  def ours? = @db[:nodes].exclude(content_hash: rows(:nodes).map { it["content_hash"] }).empty?

  # @return [Boolean] whether a test can read the fixture: all of it is there
  def loaded? = ours? && @db[:nodes].count == rows(:nodes).size

  # Puts the memory into the state of the fixture, whatever tests left in it
  #
  # @param replace [Boolean] also when it holds something else
  # @return [self]
  # @raise [Refused]
  def load!(replace: false)
    for_tests!
    migrate! # before the rows go in: what HTM writes to them later needs its newest tables
    raise Foreign, foreign unless replace || ours?

    @db.transaction do
      truncate
      without_vector_index { TABLES.each { fill(it) } }
      Htmseek::Memory::Relations.known(@db[:nodes].exclude(embedding: nil).select(:id)) # they are in the files
      settle_domain
    end
    # The planner's own idea of the tables comes at a time of its own choosing otherwise
    @db.run("ANALYZE #{TABLES.join(", ")}")
    self
  end

  # @return [Boolean] whether the htm at hand has migrations that the memory has not had
  def behind?
    HTM::Database::Migrations.sets.any? do |set|
      (HTM::Database::Migrations.available(set).map { it[:version] } - HTM::Database::Migrations.applied_versions(set)).any?
    end
  end

  # Brings the tables of HTM's own database up to date; a database made by an older htm lacks some
  #
  # @return [self]
  # @raise [Refused]
  def migrate!
    for_tests!
    if behind?
      HTM::Database.migrate
      HtmseekRecord.descendants.each { it.set_dataset(it.table_name) } # their tables may not have been there
    end
    self
  end

  # Takes everything out, for the tests of what an empty memory answers. The
  # collection is there, without a document.
  #
  # @return [self]
  # @raise [Refused]
  def empty!
    for_tests!
    raise Foreign, foreign unless ours?

    truncate
    fill("htmseek_collections")
    settle_domain
    self
  end

  # Takes away what searches left: they are logged, and what they find counts as
  # accessed. A tenth of the work of loading everything. What else tests write,
  # they roll back.
  #
  # @return [self]
  def forget_searches!
    @db.transaction do
      @db[:recall_logs].delete
      @db[:robots].exclude(id: rows(:robots).map { it["id"] }).delete
      fill("recall_logs")
      rows(:nodes).each do |row|
        was = { access_count: row["access_count"], last_accessed: Time.iso8601(row["last_accessed"]), updated_at: Time.iso8601(row["updated_at"]) }
        @db[:nodes].where(id: row["id"]).exclude(was).update(was)
      end
    end
    self
  end

  private
    def name = @db.get(Sequel.function(:current_database))

    # Only what is named so is ever emptied, even with replace
    def for_tests!
      raise Refused, "#{name} is not a database for tests: its name does not end in _test." unless name.end_with?("_test")
    end

    def truncate = @db.run("TRUNCATE #{(@db.tables - %i[schema_migrations htmseek_schema_migrations]).join(", ")} RESTART IDENTITY CASCADE")

    def foreign
      "#{name} holds memories that are not the fixture's, and they were left alone. " \
        "Name an empty database with HTMSEEK_SERVICE_NAME, or replace what is in this one: RAILS_ENV=test bin/rails htmseek:fixture:load REPLACE=1"
    end

    # To build the index of the embeddings at once takes a tenth of the time
    def without_vector_index
      indexes = @db.fetch("SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'nodes' AND indexdef LIKE '% hnsw %'").all
      indexes.each { @db.run("DROP INDEX #{@db.literal(it[:indexname].to_sym)}") }
      yield
      indexes.each { @db.run(it[:indexdef]) }
    end

    # The collection reads with the domain that the files name, or with the first of
    # these that is there: all of them are needed by the tests in test/plugins only.
    # The sources come with FeedFixture.
    def settle_domain
      collection = Collection.first(slug: SLUG)
      collection.this.update(domain: INSTEAD.find { Htmseek.registry.domain(it) }) unless collection.reading_domain
      collection.refresh
      [ collection.namespace, collection.answers_namespace ].each { HTM::Domain.assign(it, collection.reading_domain.profiles) }
    end

    # PostgreSQL turns the JSON into the columns' types
    def fill(table)
      list = rows(table)
      return if list.empty?

      columns = list.first.keys.map { @db.literal(it.to_sym) }.join(", ")
      list    = list.map { it.merge("embedding" => self.class.unpack(it["embedding"])) } if table == "nodes"
      @db["INSERT INTO #{table} (#{columns}) SELECT #{columns} FROM jsonb_populate_recordset(NULL::#{table}, ?::jsonb) ORDER BY id", JSON.generate(list)].insert
      @db.get(Sequel.function(:setval, Sequel.function(:pg_get_serial_sequence, table, "id"), list.map { it["id"] }.max))
    end
end
