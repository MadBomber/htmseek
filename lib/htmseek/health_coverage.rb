# frozen_string_literal: true

module Htmseek
  module Health
    # Memories of the namespace that are texts, each with the document it is a
    # piece of now, and the propositions that were taken from those. One that only an
    # earlier version had is none, and so is what something else than HTMseek wrote
    # there, as the htm command does: no search finds it, see Numbers#loose.
    TEXTS = <<~SQL
      nodes n
      LEFT JOIN (SELECT p.node_id, v.document_id, v.current FROM htmseek_pieces p JOIN htmseek_versions v ON v.id = p.version_id) held
        ON held.node_id = n.id AND n.epistemic_status = 'asserted'
      WHERE (held.current OR (held.node_id IS NULL AND n.epistemic_status = 'extracted' AND EXISTS (
        SELECT 1 FROM node_links taken JOIN htmseek_pieces p ON p.node_id = taken.to_node_id WHERE taken.from_node_id = n.id AND taken.kind = 'derived_from')))
        AND n.deleted_at IS NULL
    SQL
    # What is counted once however many pieces it is in
    DOCUMENT = "COALESCE(held.document_id, -n.id)"

    # What the memories have: a vector, tags, entities and so on. A document in
    # pieces has a vector when each of them has one, and the rest when one has it.
    module Coverage
      COVERED = { embedding: "A vector", related: "Links to memories like it", tags: "Tags", filed: "%s terms", entities: "Entities" }.freeze

      module_function

      # @param title [String, nil] of the vocabularies; nil when there are none
      # @return [Array<Hash>] what articles and propositions have: { id:, name:, articles: { have:, of: }, propositions: { have:, of: } }
      def read(db, title = nil)
        rows = db.fetch(<<~SQL, HTM::Namespace.home).to_hash(:kind)
          WITH memories AS (
            SELECT CASE n.epistemic_status WHEN 'extracted' THEN 'propositions' ELSE 'articles' END AS kind, #{DOCUMENT} AS thing, n.embedding IS NOT NULL AS embedding,
                   EXISTS (SELECT 1 FROM node_tags t WHERE t.node_id = n.id AND t.deleted_at IS NULL) AS tags,
                   EXISTS (SELECT 1 FROM node_tags t JOIN tags g ON g.id = t.tag_id AND g.vocabulary_term_id IS NOT NULL
                           WHERE t.node_id = n.id AND t.deleted_at IS NULL) AS filed,
                   EXISTS (SELECT 1 FROM node_entities e WHERE e.node_id = n.id) AS entities,
                   EXISTS (SELECT 1 FROM node_relationships r WHERE r.source_id = n.id) AS related
            FROM #{TEXTS} AND n.namespace = ? AND n.epistemic_status IN ('asserted', 'extracted')
          ), things AS (
            SELECT kind, bool_and(embedding) AS embedding, bool_or(tags) AS tags, bool_or(filed) AS filed, bool_or(entities) AS entities, bool_or(related) AS related
            FROM memories GROUP BY kind, thing
          )
          SELECT kind, count(*) AS every, #{COVERED.keys.map { "count(*) FILTER (WHERE #{it}) AS #{it}" }.join(", ")} FROM things GROUP BY kind
        SQL
        names = title ? COVERED : COVERED.except(:filed)
        names.map do |id, name|
          articles, propositions = rows.values_at("articles", "propositions").map { having(it, id) }
          { id: id.to_s, name: format(name, title), articles:, propositions: }
        end
      end

      # @param row [Hash, nil] counts of one kind of memory
      # @return [Hash] have: those with the thing, of: all
      def having(row, thing)
        have, all = row&.values_at(thing, :every)
        { have: have.to_i, of: all.to_i }
      end
    end
  end
end
