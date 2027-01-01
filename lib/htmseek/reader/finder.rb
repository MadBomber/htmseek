# frozen_string_literal: true

module Htmseek
  class Reader
    # What is called something, for the palette: documents by their titles, names and terms.
    # Nothing is read but what is found.
    class Finder
      MOST    = 8   # of each kind
      WORDS   = 6   # that are looked at
      LONGEST = 100 # characters

      # Whether a document that is there holds one of the memories that a name or a term has, or what it was taken from. Else the
      # drawer has nothing to show: the htm command may have written them there. It is asked of the best ones until
      # there are enough, and of no other, as it takes long. COALESCE keeps PostgreSQL from working it out for all first.
      HELD = <<~SQL.gsub(/\s+/, " ").strip
        COALESCE((SELECT TRUE FROM %s JOIN nodes node ON node.id = said.node_id AND node.deleted_at IS NULL
          JOIN LATERAL (SELECT node.id UNION ALL SELECT link.to_node_id FROM node_links link WHERE link.from_node_id = node.id AND link.kind = 'derived_from') origin ON TRUE
          JOIN htmseek_pieces piece ON piece.node_id = origin.id JOIN htmseek_versions version ON version.id = piece.version_id AND version.current
          JOIN htmseek_documents document ON document.id = version.document_id AND document.forgotten_at IS NULL LIMIT 1), FALSE)
      SQL

      # Those that a memory which is there names, what most of them name first
      NAMES = <<~SQL
        SELECT 'entity' AS kind, best.id, best.name, replace(best.entity_type, '_', ' ') AS note FROM (
          SELECT entity.id, entity.name, entity.entity_type, lower(entity.name) = :whole AS whole, starts_with(lower(entity.name), :first) AS first, count(*) AS memories
          FROM entities entity
          JOIN node_entities mention ON mention.entity_id = entity.id JOIN nodes node ON node.id = mention.node_id AND node.deleted_at IS NULL
          WHERE entity.namespace = :home AND entity.deleted_at IS NULL AND entity.merged_into_id IS NULL
            AND (entity.name ILIKE ALL (:patterns) OR EXISTS (SELECT 1 FROM entity_aliases other WHERE other.entity_id = entity.id AND other.alias ILIKE ALL (:patterns)))
          GROUP BY entity.id ORDER BY whole DESC, first DESC, memories DESC, entity.id
        ) best
        WHERE #{format(HELD, "(SELECT node_id FROM node_entities WHERE entity_id = best.id) said")}
        ORDER BY best.whole DESC, best.first DESC, best.memories DESC, best.id LIMIT :most
      SQL

      # own: the tags that came with the documents, by what is written there. found: those and the tags whose own name
      # has the words, each once. Only of these is it counted how many memories have them: with the count in the same
      # step, every tag of the collection was joined to its memories before any was left out.
      TERMS = <<~SQL
        WITH own AS (
          SELECT filed.path, bool_or(lower(filed.names[cardinality(filed.names)]) = :whole) AS whole FROM htmseek_filings filed
          JOIN htmseek_collections collection ON collection.id = filed.collection_id AND collection.namespace = :home
          WHERE filed.names[cardinality(filed.names)] ILIKE ALL (:patterns) GROUP BY filed.path
        ), found AS (
          SELECT tag.id, tag.name, term.label, term.vocabulary, NULL::boolean AS whole FROM tags tag LEFT JOIN vocabulary_terms term ON term.id = tag.vocabulary_term_id
          WHERE tag.namespace = :home AND tag.deleted_at IS NULL AND concat_ws(' ', replace(regexp_replace(tag.name, '^.*:', ''), '-', ' '), term.label) ILIKE ALL (:patterns)
          UNION ALL
          SELECT tag.id, tag.name, NULL, NULL, own.whole FROM own JOIN tags tag ON tag.name = own.path AND tag.namespace = :home AND tag.deleted_at IS NULL
        ), once AS (
          SELECT id, name, max(label) AS label, max(vocabulary) AS vocabulary, bool_or(whole) AS whole FROM found GROUP BY id, name
        )
        SELECT best.id, best.name, best.label, best.vocabulary FROM (
          SELECT once.id, once.name, once.label, once.vocabulary, used.memories, coalesce(once.whole, lower(coalesce(once.label, once.name)) = :whole) AS whole FROM once
          JOIN LATERAL (SELECT count(*) AS memories FROM node_tags held JOIN nodes node ON node.id = held.node_id AND node.deleted_at IS NULL
                        WHERE held.tag_id = once.id AND held.deleted_at IS NULL) used ON used.memories > 0
          ORDER BY whole DESC, used.memories DESC, once.id
        ) best
        WHERE #{format(HELD, "(SELECT node_id FROM node_tags WHERE tag_id = best.id AND deleted_at IS NULL) said")}
        ORDER BY best.whole DESC, best.memories DESC, best.id LIMIT :most
      SQL

      # @param text [String] what somebody typed
      # @param titles [Hash{String => String}] name of a vocabulary => what it is called
      def initialize(text, titles: {})
        @text   = text.to_s.scrub("").delete("\0").squish.downcase.first(LONGEST).strip
        @titles = titles
      end

      # @return [Array<Hash>] kind:, id:, name: and note:
      def to_a = words.empty? ? [] : [ *names, *terms, *documents ]

      private

      def words    = @words ||= @text.split.first(WORDS)
      def patterns = words.map { "%#{HTM.db.dataset.escape_like(it)}%" }

      # Also by what its source calls it, such as a number
      def documents
        live  = Graph::Rows::LIVE[HTM.db, HTM::Namespace.home].where(id: Lookup.held.select(:document_id))
        title = Sequel[:title]
        named = patterns.map { title.ilike(it) }.reduce(:&)
        found = live.where(named | { Sequel.function(:lower, :key) => @text }).order(Sequel.desc(:date, nulls: :last), Sequel.desc(:id)).limit(MOST)
        found.select_map(%i[id title date]).map { |id, name, date| { kind: "article", id:, name:, note: date&.year.to_s } }
      end

      def names = ask(NAMES).all

      def terms
        FreeTags.named(ask(TERMS).all).map do |row|
          id, label, vocabulary = row.values_at(:id, :label, :vocabulary)
          words = written(row)
          { kind: "tag", id:, name: label || words.last, note: [ vocabulary ? @titles.fetch(vocabulary, vocabulary) : "tag", *words[-2] ].join(", in ") }
        end
      end

      # @param row [Hash] of a tag, see FreeTags.named
      # @return [Array<String>] its levels in words; of one that came with the documents, what is written there, without the prefix
      def written(row)
        path, names = row.values_at(:name, :names)
        names ? names.drop(TagPath.depth(FreeTags.owner(path).prefix)) : TagPath.in_words(path)
      end

      def ask(sql) = HTM.db.fetch(sql, home: HTM::Namespace.home, patterns: Sequel.pg_array(patterns, :text), whole: @text, first: words.first, most: MOST)
    end
  end
end
