# frozen_string_literal: true

module Htmseek
  module Health
    # What the memories have: a vector, tags, entities and so on
    module Coverage
      COVERED = { embedding: "A vector", related: "Links to memories like it", tags: "Tags", mesh: "MeSH terms", entities: "Entities" }.freeze

      module_function

      # @return [Array<Hash>] what articles and propositions have: { id:, name:, articles: { have:, of: }, propositions: { have:, of: } }
      def read(db)
        rows = db.fetch(<<~SQL, HTM.config.namespace).to_hash(:kind)
          SELECT CASE epistemic_status WHEN 'extracted' THEN 'propositions' ELSE 'articles' END AS kind, count(*) AS every,
                 count(embedding) AS embedding,
                 count(*) FILTER (WHERE EXISTS (SELECT 1 FROM node_tags t WHERE t.node_id = n.id AND t.deleted_at IS NULL)) AS tags,
                 count(*) FILTER (WHERE EXISTS (SELECT 1 FROM node_tags t JOIN tags g ON g.id = t.tag_id AND g.vocabulary_term_id IS NOT NULL
                                                WHERE t.node_id = n.id AND t.deleted_at IS NULL)) AS mesh,
                 count(*) FILTER (WHERE EXISTS (SELECT 1 FROM node_entities e WHERE e.node_id = n.id)) AS entities,
                 count(*) FILTER (WHERE EXISTS (SELECT 1 FROM node_relationships r WHERE r.source_id = n.id)) AS related
          FROM nodes n
          WHERE n.deleted_at IS NULL AND n.namespace = ? AND n.epistemic_status IN ('asserted', 'extracted')
          GROUP BY 1
        SQL
        COVERED.map do |id, name|
          articles, propositions = rows.values_at("articles", "propositions").map { having(it, id) }
          { id: id.to_s, name:, articles:, propositions: }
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
