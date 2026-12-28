# frozen_string_literal: true

module Htmseek
  class Reader
    # What is called something, for the palette: documents by their titles, names and terms.
    # Nothing is read but what is found.
    class Finder
      MOST    = 8   # of each kind
      WORDS   = 6   # that are looked at
      LONGEST = 100 # characters

      # Those that a memory which is there names, what most of them name first
      NAMES = <<~SQL
        SELECT 'entity' AS kind, entity.id, entity.name, replace(entity.entity_type, '_', ' ') AS note FROM entities entity
        JOIN node_entities mention ON mention.entity_id = entity.id JOIN nodes node ON node.id = mention.node_id AND node.deleted_at IS NULL
        WHERE entity.namespace = :home AND entity.deleted_at IS NULL AND entity.merged_into_id IS NULL
          AND (entity.name ILIKE ALL (:patterns) OR EXISTS (SELECT 1 FROM entity_aliases other WHERE other.entity_id = entity.id AND other.alias ILIKE ALL (:patterns)))
        GROUP BY entity.id ORDER BY lower(entity.name) = :whole DESC, starts_with(lower(entity.name), :first) DESC, count(*) DESC, entity.id LIMIT :most
      SQL

      TERMS = <<~SQL
        SELECT tag.id, tag.name AS path, term.label, term.vocabulary FROM tags tag LEFT JOIN vocabulary_terms term ON term.id = tag.vocabulary_term_id
        JOIN node_tags held ON held.tag_id = tag.id AND held.deleted_at IS NULL JOIN nodes node ON node.id = held.node_id AND node.deleted_at IS NULL
        WHERE tag.namespace = :home AND tag.deleted_at IS NULL AND concat_ws(' ', replace(regexp_replace(tag.name, '^.*:', ''), '-', ' '), term.label) ILIKE ALL (:patterns)
        GROUP BY tag.id, term.id ORDER BY lower(coalesce(term.label, tag.name)) = :whole DESC, count(*) DESC, tag.id LIMIT :most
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
        ask(TERMS).map do |row|
          id, path, label, vocabulary = row.values_at(:id, :path, :label, :vocabulary)
          { kind: "tag", id:, name: label || TagPath.label(path), note: [ vocabulary ? @titles.fetch(vocabulary, vocabulary) : "tag", *TagPath.in_words(path)[-2] ].join(", in ") }
        end
      end

      def ask(sql) = HTM.db.fetch(sql, home: HTM::Namespace.home, patterns: Sequel.pg_array(patterns, :text), whole: @text, first: words.first, most: MOST)
    end
  end
end
