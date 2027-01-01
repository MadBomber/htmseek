# frozen_string_literal: true

# How long a result set takes. Fills a collection of made-up documents once, 4,000 in 42,000
# pieces unless DOCUMENTS says otherwise, and prints what each question takes. No model is asked.
#
#   HTMSEEK_SERVICE_NAME=mine bin/rails db:prepare htmseek:database
#   HTMSEEK_SERVICE_NAME=mine ruby script/narrowing_times.rb
#
# It writes to the database <service>_development, so a service of one's own has to be named.
abort "Name a database of your own: HTMSEEK_SERVICE_NAME=mine" if [ "", "htmseek" ].include?(ENV["HTMSEEK_SERVICE_NAME"].to_s)
abort "The tests' database is not for this." if ENV["RAILS_ENV"] == "test"

ENV["HTMSEEK_PLUGINS"] = "plugins:test/fixtures/plugins" # their facets and terms are what is counted here
require_relative "../config/environment"

# Made-up documents, written past HTM, which would take hours
class MadeUp
  NAME      = "Narrowing times"
  DOCUMENTS = Integer(ENV.fetch("DOCUMENTS", 4_000))
  PIECES    = 6..15 # of a document, 10.5 on average
  WORDS     = 125   # of a piece, about 1,000 characters: HTM cuts at 1,024. The word of rank r is as frequent as 1/r
  KNOWN     = 5_000 # different words
  TERMS     = 400   # 20 below each of 20
  NAMES     = 3_000
  MENTIONS  = 8     # of a piece
  WIDTH     = 768   # of an embedding

  # word(n) makes a word of a number, zipf(n) picks a number up to n
  HELPERS = <<~SQL
    CREATE OR REPLACE FUNCTION pg_temp.zipf(most int) RETURNS int LANGUAGE sql VOLATILE AS 'SELECT floor(power(most, random()))::int';
    CREATE OR REPLACE FUNCTION pg_temp.word(number int) RETURNS text LANGUAGE sql IMMUTABLE AS $$
      SELECT substr('bdfgklmnprtvz', 1 + number % 13, 1) || substr('aou', 1 + number / 13 % 3, 1) || substr('bdfgklmnprtvz', 1 + number / 39 % 13, 1)
          || substr('aou', 1 + number / 507 % 3, 1) || substr('kmpt', 1 + number / 1521 % 4, 1) || 'o' || substr('kmpt', 1 + number / 6084 % 4, 1) $$;
    SELECT setseed(0.41);
    SET LOCAL statement_timeout = 0;
  SQL

  STEPS = {
    "documents" => <<~SQL,
      INSERT INTO htmseek_documents (collection_id, kind, key, title, date, facets, imported_at)
      SELECT :collection, 'shelf', 'made-' || n, 'Made up ' || n || ' on ' || pg_temp.word(pg_temp.zipf(:known)), make_date(1980 + floor(46 * sqrt(random()))::int, 1 + floor(12 * random())::int, 1),
        jsonb_build_object('room', 'room ' || pg_temp.zipf(60), 'keywords', jsonb_build_array('key ' || pg_temp.zipf(300), 'key ' || 300 + pg_temp.zipf(300)),
                           'authors', jsonb_build_array('Person ' || pg_temp.zipf(8000), 'Person ' || 8000 + pg_temp.zipf(8000))), now()
      FROM generate_series(1, :documents) n
    SQL
    "versions" => <<~SQL,
      INSERT INTO htmseek_versions (document_id, number, digest, text, current, fetched_at)
      SELECT id, 1, md5(title), title, true, now() FROM htmseek_documents WHERE collection_id = :collection
    SQL
    "listings" => <<~SQL,
      INSERT INTO htmseek_listings (source_id, document_id, last_seen_at)
      SELECT CASE WHEN id % 4 = 0 THEN :other ELSE :source END, id, now() FROM htmseek_documents WHERE collection_id = :collection
    SQL
    "memories" => <<~SQL,
      INSERT INTO nodes (content, token_count, content_hash, metadata, occurred_at, namespace)
      SELECT CASE WHEN piece = 0 THEN document.title || E'\\n\\n' ELSE '' END || made.text, 250, md5(document.id || ':' || piece),
        document.facets || jsonb_build_object('document_id', document.id, 'piece', piece, 'kind', 'shelf', 'dated', true,
                                              'source_ids', jsonb_build_array(CASE WHEN document.id % 4 = 0 THEN :other ELSE :source END)),
        document.date, :namespace
      FROM htmseek_documents document
      CROSS JOIN LATERAL generate_series(0, :fewest - 1 + document.id % :spread) piece
      CROSS JOIN LATERAL (SELECT string_agg(pg_temp.word(pg_temp.zipf(:known)), ' ') || '.' AS text FROM generate_series(1, :words) WHERE document.id + piece > 0) made
      WHERE document.collection_id = :collection
    SQL
    "pieces" => <<~SQL,
      INSERT INTO htmseek_pieces (version_id, node_id, position)
      SELECT version.id, node.id, (node.metadata ->> 'piece')::int FROM nodes node
      JOIN htmseek_versions version ON version.document_id = (node.metadata ->> 'document_id')::bigint WHERE node.namespace = :namespace
    SQL
    "terms" => <<~SQL,
      INSERT INTO vocabulary_terms (vocabulary, external_id, label, path)
      SELECT 'beds', 'made-' || n, 'Bed ' || n, 'beds:bed-' || n % 20 || CASE WHEN n >= 20 THEN ':part-' || n ELSE '' END FROM generate_series(0, :terms) n
    SQL
    "tags" => <<~SQL,
      INSERT INTO tags (name, namespace, vocabulary_term_id) SELECT path, :namespace, id FROM vocabulary_terms WHERE external_id LIKE 'made-%'
    SQL
    "filed" => <<~SQL,
      INSERT INTO node_tags (node_id, tag_id)
      SELECT DISTINCT node.id, tag.id FROM nodes node
      CROSS JOIN generate_series(1, 5) nth
      JOIN LATERAL (SELECT 'made-' || floor(power(:terms, abs(hashint8(((node.metadata ->> 'document_id')::bigint * 7) + nth)) / 2147483648.0))::int AS code) picked ON true
      JOIN vocabulary_terms term ON term.external_id = picked.code JOIN tags tag ON tag.vocabulary_term_id = term.id AND tag.namespace = :namespace
      WHERE node.namespace = :namespace
    SQL
    "names" => <<~SQL,
      INSERT INTO entities (name, entity_type, namespace)
      SELECT initcap(pg_temp.word(n)) || ' ' || n, (ARRAY['plant', 'pest', 'soil', 'tool', 'place'])[1 + n % 5], :namespace FROM generate_series(1, :names) n
    SQL
    "mentions" => <<~SQL,
      INSERT INTO node_entities (node_id, entity_id, surface_text)
      SELECT DISTINCT ON (picked.node, picked.number) picked.node, entity.id, entity.name FROM (
        SELECT node.id AS node, pg_temp.zipf(:names) AS number FROM nodes node CROSS JOIN generate_series(1, :mentions) WHERE node.namespace = :namespace
      ) picked JOIN (SELECT id, name, row_number() OVER (ORDER BY id) AS number FROM entities WHERE namespace = :namespace) entity USING (number)
    SQL
    "embeddings" => <<~SQL
      UPDATE nodes SET embedding = made.vector::sparsevec, embedding_dimension = :width FROM (
        SELECT node.id, '{' || string_agg(place || ':' || round((random() - 0.5)::numeric, 3), ',') || '}/2000' AS vector
        FROM nodes node CROSS JOIN generate_series(1, :width) place WHERE node.namespace = :namespace GROUP BY node.id
      ) made WHERE made.id = nodes.id
    SQL
  }.freeze

  # Built again at the end: that is quicker than one by one
  SLOW_INDEXES = %w[idx_nodes_embedding idx_nodes_content_trgm_gist idx_nodes_content_trgm idx_nodes_content_gin].freeze

  # @return [Collection] filled
  def self.collection = Collection.first(name: NAME) || new.fill

  def fill
    HTM.db.transaction do
      @collection = Collection.start(name: NAME, domain: "garden", public: true)
      @sources    = %w[main other].map { |where| Source.create(collection_id: @collection.id, kind: "shelf", name: where.capitalize, where:, every_hours: 24, paused: true) }
      HTM.db.run(HELPERS)
      without_indexes { STEPS.each { |name, sql| tell(name) { HTM.db.fetch(sql, **values).all } } }
    end
    tell("vacuum") { HTM.db.run("VACUUM ANALYZE") }
    @collection
  end

  private

  def values
    { collection: @collection.id, namespace: @collection.namespace, source: @sources.first.id, other: @sources.last.id, documents: DOCUMENTS, fewest: PIECES.min, spread: PIECES.size,
      words: WORDS, known: KNOWN, terms: TERMS, names: NAMES, mentions: MENTIONS, width: WIDTH }
  end

  def without_indexes
    made = HTM.db[:pg_indexes].where(indexname: SLOW_INDEXES).select_hash(:indexname, :indexdef)
    made.each_key { HTM.db.run("DROP INDEX #{it}") }
    yield
    HTM.db.run("SET LOCAL maintenance_work_mem = '2GB'")
    made.each { |name, sql| tell(name) { HTM.db.run(sql) } }
  end

  def tell(name)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    warn format("%-28s %6.1f s", name, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started)
  end
end

# What is asked, and how long each takes
class Times
  RUNS = Integer(ENV.fetch("RUNS", 7))

  # From all over the collection. An index entry of HTM's is of a value under any key, so the first ids, which are
  # also places of pieces and ids of sources, are found much slower
  DOCUMENTS_APART = 40

  # The words stand at these ranks of frequency
  WORDS = { "common" => 40, "usual" => 300, "rare" => 3_000 }.freeze

  def initialize(collection)
    @collection = collection
  end

  # @return [Hash{String => String}] what it is => the query
  def queries
    common, usual, rare = WORDS.values.map { word(it) }
    { "nothing" => "", "a word most have" => "q=#{word(5)}", "a common word" => "q=#{common}", "a usual word" => "q=#{usual}", "a rare word" => "q=#{rare}", "two words" => "q=#{common}+#{usual}",
      "a room" => "f=facet.room.room+3", "a keyword" => "f=facet.keywords.key+2", "a term" => "f=term..beds%3Abed-1", "a name" => "f=name..#{ERB::Util.url_encode(name(3))}",
      "years" => "y=2001-2010", "a word, a room, years" => "q=#{common}&f=facet.room.room+3&y=2001-2010", "a word, a term, years" => "q=#{common}&f=term..beds%3Abed-1&y=2001-2010",
      "like one" => "f=like..#{one}", "some of them" => "f=only..#{some}", "a common word, oldest" => "q=#{usual}&s=oldest" }
  end

  def print
    puts format("%-24s %7s %6s %6s %6s %6s  %s", "ms, of #{RUNS} runs", "total", "best", "middle", "worst", "known", "the parts of the middle one: count | the rest of the counts | page")
    queries.each { |name, query| puts line(name, query) }
  end

  private

  def line(name, query)
    runs = Array.new(RUNS) { forget && measure(query) }.sort_by { it[:all] }
    middle = runs[RUNS / 2]
    known  = measure(query)[:all]
    format("%-24s %7d %6d %6d %6d %6d  %s", name, middle[:total], runs.first[:all], middle[:all], runs.last[:all], known, middle.values_at(:first, :counts, :hits).map(&:round).join(" | "))
  end

  # @return [Hash] milliseconds of all api/results does, and of its parts
  def measure(query)
    set   = Htmseek::ResultSet.new(Htmseek::Query.read(query), @collection)
    parts = { first: -> { set.first }, counts: -> { set.counts.then { [ it.facets, it.terms, it.names, it.years.now ] } }, hits: -> { set.hits }, rest: -> { JSON.generate(Htmseek::ResultSet::Answer.new(set).to_h) } }
    times = parts.transform_values { milliseconds(&it) }
    { **times, all: times.values.sum, total: set.total }
  end

  def milliseconds
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
    yield
    Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - started
  end

  # HTM keeps answers for some minutes. What is known of the whole collection stays, as it does for whoever comes second
  def forget
    Htmseek::ResultSet::Asking.reset! if @first.nil?
    @first = true
    Htmseek::Memory.forget_recalls || true
  end

  def word(rank)  = HTM.db.transaction { HTM.db.run(MadeUp::HELPERS) || HTM.db.fetch("SELECT pg_temp.word(?)", rank).get }
  def name(nth)   = HTM.db[:entities].where(namespace: @collection.namespace).order(:id).offset(nth - 1).get(:name)
  def documents   = HTM.db[:htmseek_documents].where(collection_id: @collection.id).order(:id)
  def one         = documents.get(:id)

  # As many as an address takes
  def some
    ids = documents.select_map(:id).each_slice(DOCUMENTS_APART).map(&:first).first(Htmseek::Query::Filter::MOST_DOCUMENTS)
    ids.pop while ids.join("-").size > Htmseek::Query::Filter::LONGEST
    ids.join("-")
  end
end

collection = MadeUp.collection
Times.new(collection).print
