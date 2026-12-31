# Documents by the thousand, written with a few statements and without any model: each stored, in
# pieces, with propositions taken from those. No step was done on them.
module ManyDocuments
  module_function

  # @param collection [Collection]
  # @param pieces [Integer] of each
  # @param propositions [Integer] of each piece
  # @return [void]
  def make(collection, documents:, pieces: 1, propositions: 0, db: HTM.db)
    here = { collection_id: collection.id, namespace: collection.namespace, documents:, pieces:, propositions: }
    STATEMENTS.each { db[it, here].insert }
  end

  STATEMENTS = [ <<~DOCUMENTS, <<~VERSIONS, <<~PARTS, <<~PIECES, <<~PROPOSITIONS, <<~LINKS ].freeze
    INSERT INTO htmseek_documents (collection_id, kind, key, title)
    SELECT :collection_id, 'shelf', 'many-' || n, 'Many ' || n FROM generate_series(1, :documents) n
  DOCUMENTS
    INSERT INTO htmseek_versions (document_id, number, digest, text, current, fetched_at)
    SELECT id, 1, key, title, true, now() FROM htmseek_documents WHERE collection_id = :collection_id AND key LIKE 'many-%'
  VERSIONS
    INSERT INTO nodes (content, content_hash, namespace, occurred_at, metadata)
    SELECT v.text || ', part ' || n, md5(v.id || '.' || n), :namespace, now(), jsonb_build_object('version', v.id, 'part', n)
    FROM htmseek_versions v JOIN htmseek_documents d ON d.id = v.document_id CROSS JOIN generate_series(1, :pieces) n
    WHERE d.collection_id = :collection_id AND d.key LIKE 'many-%'
  PARTS
    INSERT INTO htmseek_pieces (version_id, node_id, position)
    SELECT (metadata->>'version')::bigint, id, (metadata->>'part')::int - 1 FROM nodes WHERE namespace = :namespace AND jsonb_exists(metadata, 'version')
  PIECES
    INSERT INTO nodes (content, content_hash, namespace, occurred_at, metadata)
    SELECT p.content || ' says ' || n, md5(p.id || ' says ' || n), :namespace, now(), jsonb_build_object('of', p.id)
    FROM nodes p CROSS JOIN generate_series(1, :propositions) n WHERE p.namespace = :namespace AND jsonb_exists(p.metadata, 'version')
  PROPOSITIONS
    INSERT INTO node_links (from_node_id, to_node_id, kind, process)
    SELECT id, (metadata->>'of')::bigint, 'derived_from', 'proposition_job' FROM nodes WHERE namespace = :namespace AND jsonb_exists(metadata, 'of')
  LINKS
end
