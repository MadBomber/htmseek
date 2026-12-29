require_relative "shelves"
require_relative "many_documents"

# A shelf whose books have tags as somebody wrote them, of a vocabulary that is open
module FreeTagging
  extend ActiveSupport::Concern
  include Shelves

  LABELS = Htmseek::Vocabulary.new(name: "labels", title: "Labels", item: "label", prefix: "own:labels", open: true)

  included { setup { @source = attach_shelf(collection: @collection = make_collection("Labelled")) } }

  # The vocabulary is known while the test runs
  def run
    registry = Htmseek.registry
    all, own = registry.vocabularies, registry.method(:vocabularies_for)
    registry.stub(:vocabularies, [ *all, LABELS ]) do
      registry.stub(:vocabularies_for, ->(**where) { [ *own.call(**where), *labels_of(**where) ] }) { super }
    end
  end

  # @return [Array<Vocabulary>] the open ones of a collection of that domain with sources of these kinds; a test may say others
  def labels_of(**where) = (@labels || ->(**) { [ LABELS ] }).call(**where)

  # @param codes [Array<String>] as they are written in the document
  def label(*codes) = codes.map { Htmseek::Term.new(vocabulary: "labels", code: it, name: it) }

  # Puts a book with these tags on the shelf
  def tag_book(key, *codes, text: "All about #{key}.", where: "main") = Htmseek::Shelf.items(where)[key.to_s] = { title: key.to_s.capitalize, text:, terms: label(*codes) }

  # @return [Array<String>] the tags of a memory
  def tags_on(node_id)
    HTM.db[:node_tags].join(:tags, id: :tag_id).where(node_id:, Sequel[:node_tags][:deleted_at] => nil).order(:name).select_map(:name)
  end

  def tags_of(key, source = @source) = tags_on(book(key.to_s, source).node_id)

  # @return [Array<String>] keys of the documents that a tag finds, with all below it
  def filed_below(path)
    ids = Htmseek::ResultSet.new(Htmseek::Query.read("f=term..#{path.gsub(":", "%3A")}"), @collection.refresh).ids
    Document.where(id: ids).order(:key).select_map(:key)
  end
end

# Documents by the thousand, each with tags of its own beside one that many share
module ManyTags
  module_function

  # Document n has the tag n, one of ten groups with n below it, and "Often" when n is even
  #
  # @return [void]
  def make(collection, documents:, db: HTM.db)
    ManyDocuments.make(collection, documents:, db:)
    here = { namespace: collection.namespace, prefix: FreeTagging::LABELS.prefix }
    STATEMENTS.each { db.run(db[it, here].sql) }
    collection.update(revision: collection.refresh.revision + 1)
  end

  NAMED = "(SELECT id AS node_id, substring(content FROM 'Many (\\d+)')::int AS n FROM nodes WHERE namespace = :namespace) many".freeze
  PATHS = "LATERAL (VALUES ('one-' || n), ('group-' || n % 10 || ':in-' || n), (CASE WHEN n % 2 = 0 THEN 'often' END)) own (path)".freeze
  # PostgreSQL has to know how many there are now, or it joins them one by one
  STATEMENTS = [ "ANALYZE nodes, htmseek_versions", <<~WHOSE, <<~TAGS, "ANALYZE nodes, tags", <<~LINKS, <<~FILINGS, "ANALYZE node_tags, htmseek_filings" ].freeze
    UPDATE nodes SET metadata = metadata || jsonb_build_object('document_id', v.document_id)
    FROM htmseek_versions v WHERE nodes.namespace = :namespace AND v.id = (nodes.metadata ->> 'version')::bigint
  WHOSE
    INSERT INTO tags (name, namespace) SELECT DISTINCT :prefix || ':' || path, :namespace FROM #{NAMED}, #{PATHS} WHERE path IS NOT NULL
  TAGS
    INSERT INTO node_tags (node_id, tag_id) SELECT many.node_id, tags.id FROM #{NAMED}, #{PATHS}
    JOIN tags ON tags.namespace = :namespace AND tags.name = :prefix || ':' || path
  LINKS
    INSERT INTO htmseek_filings (document_id, collection_id, path, names)
    SELECT document.id, document.collection_id, :prefix || ':' || path, string_to_array(initcap(translate(path, '-:', ' /')), '/')
    FROM (SELECT id, collection_id, substring(key FROM 6)::int AS number FROM htmseek_documents WHERE key LIKE 'many-%') document
    CROSS JOIN LATERAL (SELECT document.number AS n) many, #{PATHS}
    WHERE path IS NOT NULL AND document.collection_id = (SELECT id FROM htmseek_collections WHERE namespace = :namespace)
  FILINGS
end
