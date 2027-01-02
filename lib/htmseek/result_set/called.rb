# frozen_string_literal: true

module Htmseek
  class ResultSet
    # What is called by the words of a search: an author, a journal, a number, a tag, a name in the texts. The words are
    # looked for in the texts only, so who types the name of an author finds nothing. This offers the filter that does.
    #
    # The number at each is how many documents there are with the filter in the place of the words.
    class Called
      MOST    = 6   # that are offered
      OF_ONE  = 2   # of one facet, vocabulary or type
      LOOKED  = 50  # of each kind, the most frequent first
      WORDS   = 8   # more than these are a question, and no name
      SHORTER = 3   # letters, from which the beginning of a word will do

      # A thing with such a name. said: what stands for the same, when a value of a facet stands for several
      Candidate = Data.define(:text, :of, :filter, :mentions, :said) do
        def initialize(said: nil, **) = super
      end

      # A name without case and accents. Of letters and digits only are the words, so each can stand in a pattern
      PLAIN = "regexp_replace(normalize(lower(%s), NFD), '[\u0300-\u036f]', '', 'g')"

      VALUES = <<~SQL
        SELECT key, value, mentions FROM (
          SELECT field.key, value, count(DISTINCT node.metadata ->> 'document_id') AS mentions
          FROM nodes node, jsonb_each(node.metadata) AS field(key, held),
            jsonb_array_elements_text(CASE jsonb_typeof(held) WHEN 'array' THEN held WHEN 'string' THEN jsonb_build_array(held) ELSE '[]'::jsonb END) AS value
          WHERE node.namespace = :home AND node.deleted_at IS NULL AND jsonb_exists(node.metadata, 'document_id') AND field.key IN :keys
          GROUP BY field.key, value
        ) stored WHERE #{format(PLAIN, "value")} ~ ALL (:patterns) ORDER BY mentions DESC, value LIMIT #{LOOKED}
      SQL

      # Another name of a thing counts when it is the words and nothing else: a model wrote those, and some are far-fetched
      NAMES = <<~SQL
        SELECT entity.name, entity.entity_type AS type, (SELECT count(*) FROM node_entities mention WHERE mention.entity_id = entity.id) AS mentions
        FROM entities entity
        WHERE entity.namespace = :home AND entity.deleted_at IS NULL AND entity.merged_into_id IS NULL AND (#{format(PLAIN, "entity.name")} ~ ALL (:patterns)
          OR EXISTS (SELECT 1 FROM entity_aliases other WHERE other.entity_id = entity.id AND trim(regexp_replace(#{format(PLAIN, "other.alias")}, '[^[:alnum:]]+', ' ', 'g')) = :whole))
        ORDER BY mentions DESC, entity.name LIMIT #{LOOKED}
      SQL

      TERMS = <<~SQL
        SELECT tag.name AS path, (SELECT count(*) FROM node_tags link WHERE link.tag_id = tag.id AND link.deleted_at IS NULL) AS mentions
        FROM tags tag LEFT JOIN vocabulary_terms term ON term.id = tag.vocabulary_term_id
        WHERE tag.namespace = :home AND tag.deleted_at IS NULL
          AND (#{format(PLAIN, "coalesce(term.label, '')")} ~ ALL (:patterns) OR replace(regexp_replace(tag.name, '^.*:', ''), '-', ' ') ~ ALL (:patterns))
        ORDER BY mentions DESC, tag.name LIMIT #{LOOKED}
      SQL

      # @param set [ResultSet]
      # @param place [Place]
      def initialize(set, place)
        @set   = set
        @place = place
      end

      # @return [Array<Suggestion>] those that are called exactly that first, then the most frequent
      def to_a
        return [] if words.empty?

        @place.within { chosen(candidates).filter_map { counted(it) } }
      end

      # @return [Array<String>] those of the search, without case and accents; none when they cannot be a name
      def words
        @words ||= begin
          found = Counts::Listing.folded(@set.query.words.to_s).scan(/[[:alnum:]]+/)
          found.size <= WORDS && found.any? { it.size > 1 } ? found : []
        end
      end

      # @param all [Array<Candidate>]
      # @return [Array<Candidate>] no two that stand for the same, and not too many of one kind
      def chosen(all)
        taken = Hash.new(0)
        known = Set.new
        ranked = all.sort_by { [ exactly?(it) ? 0 : 1, -it.mentions, it.text ] }
        ranked.select { |one| known.add?([ one.of, one.said || Counts::Listing.folded(one.text) ]) && (taken[one.of] += 1) <= OF_ONE }.first(MOST)
      end

      private

      def exactly?(candidate) = Counts::Listing.folded(candidate.text).scan(/[[:alnum:]]+/) == words

      # Whole words, or else words that begin so
      def candidates
        found = looked(words.map { "\\m#{it}\\M" })
        return found if found.any? || words.any? { it.size < SHORTER }

        looked(words.map { "\\m#{it}" })
      end

      def looked(patterns)
        given = { patterns: Sequel.pg_array(patterns, :text), whole: words.join(" ") }
        [ *values(given), *terms(given), *names(given) ].reject { @set.query.has?(it.filter) || !it.filter.readable? }
      end

      def values(given)
        facets = @place.facets.select { %i[text list].include?(it.type) && it.key != Core::SOURCE.key }.to_h { [ it.key, it ] }
        return [] if facets.empty?

        HTM.db.fetch(VALUES, home: HTM::Namespace.home, keys: facets.keys, **given).map do |row|
          facet = facets.fetch(row[:key])
          said  = facet.means&.call(@place.collection, row[:value])
          Candidate.new(text: row[:value], of: facet.label, filter: filter(:facet, facet.key, row[:value]), mentions: row[:mentions], said: said&.sort)
        end
      end

      # A tag that is of no vocabulary here stands nowhere in the column either
      def terms(given)
        rows = HTM.db.fetch(TERMS, home: HTM::Namespace.home, **given).all
        tags = Counts::Tags.new(rows.map { it[:path] })
        rows.filter_map do |row|
          path  = row[:path]
          owner = @place.vocabularies.find { Counts::Tags.of?(it, path, @place) } or next
          Candidate.new(text: tags.label(path), of: owner.title, filter: filter(:term, "", path), mentions: row[:mentions])
        end
      end

      def names(given)
        HTM.db.fetch(NAMES, home: HTM::Namespace.home, **given).map do |row|
          name, type = row.values_at(:name, :type)
          Candidate.new(text: name, of: @place.domain.kind(type)&.plural || type.tr("_", " ").capitalize, filter: filter(:name, type, name), mentions: row[:mentions])
        end
      end

      def filter(kind, key, value) = Query::Filter.new(kind:, key:, value:)

      # @return [Suggestion, nil] nil when what else narrows the search leaves none
      def counted(candidate)
        filter = candidate.filter
        count  = @set.narrowed { |query| Query.new(**query.to_h, words: nil, meaning: false, sort: nil, page: 1).with(filter) }.facets(by: {})[:total]
        Suggestion.new(text: candidate.text, of: candidate.of, count:, filter: filter.to_s) if count.positive?
      end
    end
  end
end
