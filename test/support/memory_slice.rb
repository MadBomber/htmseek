require "digest"
require_relative "memory_fixture"

# Cuts the fixture out of a filled memory, which is only read. The same memory
# gives the same files.
#
# What is not taken over: when things were stored and by whose doing (all times
# are invented, a minute apart), what was searched for, and what the robots
# noted. The recalls and notes in the fixture are made up here.
class MemorySlice
  FACTS   = 6 # propositions kept of each article: those that name most
  ALIASES = 6 # of each entity
  FIRST   = Time.utc(2026, 12, 26, 9)
  NIGHT   = 10 * 60 * 60 # between the two halves of what was stored
  TIME    = /\A\d{4}-\d\d-\d\dT\d\d:\d\d/
  # Headings that a test asks for: Down Syndrome and Humans
  HEADINGS = %w[D004314 D006801].freeze

  ROBOTS = [ [ 1, "PubMed Reader", "default" ], [ 2, "Atlas Search", "default" ], [ 3, "Atlas Crew", "atlas" ] ].freeze
  # query, strategy, and which of the nodes it found
  RECALLS = [ [ "resistance training", "fulltext", 30..33 ], [ "resistance training", "vector", 31..36 ], [ "nuchal translucency", "fulltext", 60..61 ],
              [ "who treats leukemia with less chemotherapy", "hybrid", 1..4 ], [ "nothing has these words", "fulltext", nil ] ].freeze
  # question, answer, and whether it was forgotten
  NOTES = [ [ "Does resistance training make people with Down syndrome stronger?", "Trials report more strength in the lower limbs.", false ],
            [ "Is low-dose cytarabine enough?", "One trial could not show that it prevents leukemia.", false ],
            [ "What was asked by mistake?", "Nothing that anybody needs.", true ] ].freeze

  # @param db [Sequel::Database] the filled memory
  # @param pmids [Array<String>]
  def initialize(db, pmids)
    @db    = db
    @pmids = pmids
  end

  # @return [Array<String>] the numbers in a file with # comments
  def self.pmids(file = File.join(MemoryFixture::FOLDER, "pmids.txt")) = File.readlines(file).reject { it.start_with?("#") }.flat_map(&:split)

  # @param sparse [String] a sparsevec: "{1:0.5,3:-0.25}/4", counted from 1
  # @return [Array<Float>] up to the last that is not 0
  def self.numbers(sparse)
    body, size = sparse.delete_prefix("{").split("}/")
    vector = Array.new(size.to_i, 0.0)
    body.split(",").map { it.split(":") }.each { |at, value| vector[at.to_i - 1] = value.to_f }
    vector.first(vector.rindex { !it.zero? }.to_i + 1)
  end

  # Writes the fixture's files anew
  #
  # @param url [String] of the filled memory; nothing can be written to it
  # @return [Hash{String => Integer}] rows of each table
  def self.cut(url)
    db = Sequel.connect(url, connect_sqls: [ "SET default_transaction_read_only = on" ])
    db.extension :pg_array
    new(db, pmids).write
  ensure
    db&.disconnect
  end

  # @return [Hash{String => Integer}] rows of each table
  def write(folder = MemoryFixture::FOLDER)
    tables.to_h do |name, rows|
      File.write(File.join(folder, "#{name}.jsonl"), lines(rows).map { "#{JSON.generate(it)}\n" }.join)
      [ name, rows.size ]
    end
  end

  # @return [Hash{String => Array<Hash>}] see MemoryFixture::TABLES
  def tables
    @db.transaction(read_only: true) do
      @db.run("SET LOCAL timezone TO 'UTC'")
      cut = read
      cut["nodes"].concat(notes(cut["nodes"]))
      cut["recall_logs"] = recalls(cut["nodes"])
      cut["robots"]      = robots
      cut = cut.transform_values { dated(it) }.merge(timed(cut["nodes"]))
      cut.slice(*MemoryFixture::TABLES)
    end
  end

  private
    # Without the columns that have nothing in them
    def lines(rows)
      columns = rows.flat_map(&:keys).uniq.select { |name| rows.any? { !it[name].nil? } }
      [ columns, *rows.map { it.values_at(*columns) } ]
    end

    def read
      nodes    = articles + propositions
      ids      = nodes.map { it["id"] }.sort
      mentions = rows(:node_entities, node_id: ids)
      entities = entities(mentions.map { it["entity_id"] }.uniq)
      taggings = rows(:node_tags, node_id: ids, deleted_at: nil)
      tags     = rows(:tags, id: taggings.map { it["tag_id"] }.uniq)
      whose    = { entity_id: entities.map { it["id"] } }
      { "nodes" => nodes.sort_by { it["id"] }.map { node(it) }, "node_entities" => mentions, "entities" => entities, "node_tags" => taggings, "tags" => tags,
        "entity_aliases" => rows(:entity_aliases, whose).group_by { it["entity_id"] }.values.flat_map { it.first(ALIASES) }.sort_by { it["id"] },
        "entity_identifiers" => rows(:entity_identifiers, whose), "authority_records" => records(entities), "vocabulary_terms" => terms(tags),
        "node_links" => rows(:node_links, from_node_id: ids, to_node_id: ids), "node_relationships" => rows(:node_relationships, source_id: ids, target_id: ids).map { it.merge("weight" => it["weight"].round(6)) },
        "robot_nodes" => rows(:robot_nodes, node_id: ids).map { it.merge("robot_id" => 1) } }
    end

    # @return [Array<Hash>] rows as JSON has them, in the order of their ids
    def rows(table, conditions) = json(@db[table].where(conditions))
    def json(dataset)           = dataset.order(:id).select_map(Sequel.function(:to_jsonb, dataset.first_source_alias).cast(:text)).map { JSON.parse(it) }

    # The memories of the documents
    def articles = @articles ||= rows(:nodes, deleted_at: nil, id: documents["htmseek_pieces"].map { it["node_id"] })

    # @return [Hash{String => Array<Hash>}] the collection, its documents about the articles, and what each of those has
    def documents
      @documents ||= begin
        collections = rows(:htmseek_collections, slug: MemoryFixture::SLUG)
        documents   = rows(:htmseek_documents, collection_id: ids(collections), key: @pmids).map { it.merge("scope_source_id" => nil) }
        versions    = rows(:htmseek_versions, document_id: ids(documents), current: true)
        { "htmseek_collections" => collections, "htmseek_documents" => documents, "htmseek_versions" => versions,
          "htmseek_pieces" => rows(:htmseek_pieces, version_id: ids(versions)), "htmseek_enrichments" => rows(:htmseek_enrichments, document_id: ids(documents), state: "done") }
      end
    end

    def ids(rows) = rows.map { it["id"] }

    def propositions
      parents = articles.map { it["id"] }
      links   = @db[:node_links].where(to_node_id: parents, kind: "derived_from").select_map(%i[to_node_id from_node_id])
      named   = @db[:node_entities].where(node_id: links.map(&:last)).group_and_count(:node_id).to_hash(:node_id, :count)
      kept    = links.group_by(&:first).values.flat_map { |own| own.map(&:last).sort_by { |id| [ -named.fetch(id, 0), id ] }.first(FACTS) }
      rows(:nodes, id: kept)
    end

    # With those that others were merged into
    def entities(ids)
      found = rows(:entities, id: ids)
      more  = found.filter_map { it["merged_into_id"] } - ids
      more.empty? ? found : entities(ids + more)
    end

    # The official records that an entity's name or identifier stands for
    def records(entities)
      names = Sequel.pg_array(entities.map { it["name"].downcase }, :text)
      known = @db[:entity_identifiers].where(entity_id: entities.map { it["id"] }).select(:external_id)
      json(@db[:authority_records].where(Sequel.lit("folded && ?", names)).or(external_id: known))
    end

    # The headings used, and all that are above them in the tree
    def terms(tags)
      paths = tags.map { it["name"].split(":") }.flat_map { |levels| (1..levels.size).map { levels.first(it).join(":") } }.uniq
      json(@db[:vocabulary_terms].where(path: paths).or(external_id: HEADINGS))
    end

    # A day without a time is the same day everywhere
    def node(row)
      row.merge("embedding" => packed(row["embedding"]), "occurred_at" => "#{row["occurred_at"][0, 10]}T00:00:00+00:00", "access_count" => 0)
    end

    # One byte for each number: a tenth of the size, and cosines differ in the third place only
    def packed(sparse)
      numbers = self.class.numbers(sparse)
      largest = numbers.map(&:abs).max
      MemoryFixture.pack(numbers.map { (it / largest * 127).round })
    end

    def robots = ROBOTS.map { |id, name, namespace| { "id" => id, "name" => name, "created_at" => nil, "last_active" => nil, "namespace" => namespace } }

    def notes(nodes)
      base = nodes.select { it["epistemic_status"] == "extracted" }
      NOTES.each_with_index.map do |(question, answer, forgotten), at|
        proof = base.rotate(at * 40).first(2)
        text  = "#{question}\n\n#{answer}"
        proof.first.merge("id" => nodes.last["id"] + at + 1, "content" => text, "content_hash" => Digest::SHA256.hexdigest(text), "token_count" => text.split.size,
                          "namespace" => documents["htmseek_collections"].first["answers_namespace"], "epistemic_status" => "inferred", "confidence" => 0.8, "time_source" => "recorded",
                          "occurred_at" => FIRST.iso8601, "deleted_at" => (FIRST.iso8601 if forgotten),
                          "metadata" => { "source" => "atlas_crew", "question" => question, "reasoning" => "Two statements were checked.", "page" => "20261226-1200#{10 + at}-abcdef",
                                          "memory_ids" => proof.map { it["id"] } })
      end
    end

    # Counts what is found as accessed, as HTM does
    def recalls(nodes)
      RECALLS.each_with_index.map do |(query, strategy, places), at|
        found = places ? nodes[places].to_a : []
        found.each { it["access_count"] += 1 }
        { "id" => at + 1, "robot_id" => 2, "query" => query, "strategy" => strategy, "filters" => { "limit" => 10 }, "result_count" => found.size,
          "results" => found.each_with_index.map { |node, rank| { "id" => node["id"], "score" => (1.0 / (61 + rank)).round(6) } }, "created_at" => nil, "namespace" => "default" }
      end
    end

    # Every time at which something was stored is replaced by an invented one
    def dated(rows)
      rows.each_with_index.map do |row, at|
        time = FIRST + (at * 60 * 240 / [ rows.size, 240 ].max) + (at * 2 < rows.size ? 0 : NIGHT)
        row.to_h { |name, value| [ name, own_time?(name, value) ? time.iso8601 : redated(value, time) ] }
      end
    end

    # What a document has is of the time at which its memory was stored
    #
    # @param nodes [Array<Hash>] with their invented times
    def timed(nodes)
      times    = nodes.to_h { it.values_at("id", "created_at") }
      versions = documents["htmseek_pieces"].to_h { [ it["version_id"], times[it["node_id"]] ] }
      stored   = documents["htmseek_versions"].to_h { [ it["document_id"], versions[it["id"]] ] }
      documents.to_h { |table, rows| [ table, rows.map { |row| stamped(row, stored_at(table, row, times, stored)) } ] }
    end

    def stored_at(table, row, memories, documents)
      case table
      when "htmseek_collections" then FIRST.iso8601
      when "htmseek_documents"   then documents[row["id"]]
      when "htmseek_pieces"      then memories[row["node_id"]]
      else documents[row["document_id"]]
      end
    end

    def stamped(row, time) = row.to_h { |name, value| [ name, value && name.end_with?("_at") ? time : value ] }

    # A row that was never deleted stays so
    def own_time?(name, value) = name.match?(/_at\z|\Alast_a/) && name != "occurred_at" && !(name == "deleted_at" && value.nil?)

    # Stamps inside of metadata
    def redated(value, time)
      case value
      when Hash then value.transform_values { it.is_a?(String) && it.match?(TIME) || it.is_a?(Hash) ? redated(it, time) : it }
      when TIME then value.size > 25 ? time.iso8601 : value
      else value
      end
    end
end
