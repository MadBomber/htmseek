# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # HTM counts the 1,000 most frequent tags of a level and no more. An open vocabulary may have
      # many more, and who looks for one by its name wants the rare ones too. So the tags of that name
      # which HTM did not list are looked up, with their documents, and HTM says which of those match.
      class Rare
        # The most documents that HTM is asked about, which is as many as it names in one answer
        FEW = KEPT

        # counts: path => documents; cut: whether there are tags with the name beside these
        Answer = Data.define(:counts, :cut)

        # Those with few documents first come first, up to FEW in all; documents is nil for the others.
        # Whose a memory is, is what HTM counts by: see Memory::Holding.
        SQL = <<~SQL
          WITH named AS (
            SELECT DISTINCT array_to_string((string_to_array(filed.path, ':'))[1:%<level>d], ':') AS path FROM htmseek_filings filed
            JOIN htmseek_collections collection ON collection.id = filed.collection_id AND collection.namespace = :home
            WHERE filed.path > :under || ':' AND filed.path < :under || ';' AND strpos(lower(filed.names[%<own>d]), :like) > 0
          ), held AS (
            SELECT named.path, array_agg(DISTINCT (node.metadata ->> 'document_id')::bigint) AS documents FROM named
            JOIN tags tag ON array_to_string((string_to_array(tag.name, ':'))[1:%<level>d], ':') = named.path AND tag.namespace = :home AND tag.deleted_at IS NULL
            JOIN node_tags link ON link.tag_id = tag.id AND link.deleted_at IS NULL
            JOIN nodes node ON node.id = link.node_id AND node.deleted_at IS NULL AND jsonb_exists(node.metadata, 'document_id')
            WHERE named.path <> ALL (:known) GROUP BY named.path
          ), ranked AS (
            SELECT path, documents, sum(cardinality(documents)) OVER (ORDER BY cardinality(documents) > :few, cardinality(documents) DESC, path) AS together FROM held
          )
          SELECT path, CASE WHEN together <= :few THEN documents END AS documents FROM ranked ORDER BY together LIMIT :few + 1
        SQL

        # @param under [String] the tag above the level
        # @param like [String] a part of the name, in small letters
        # @param known [Array<String>] tags of the level that HTM did list
        def initialize(under, like, known: [])
          @under = under
          @like  = like
          @known = known
        end

        # @param set [ResultSet]
        # @return [Answer] the most frequent first
        def in(set)
          rows = held
          tags = rows.select { it[:documents] }.to_h { it.values_at(:path, :documents) }
          Answer.new(counts: counted(tags, set).sort_by { |path, count| [ -count, path ] }.to_h, cut: rows.size > tags.size)
        end

        # @param tags [Hash{String => Array<Integer>}] path => the documents that have it
        # @param set [ResultSet]
        # @return [Hash{String => Integer}] how many of them the set has, without those it has none of
        def counted(tags, set)
          return {} if tags.empty?

          inside = set.narrowed { self.class.only(it, tags.values.flatten.uniq) }.ids
          tags.transform_values { (it & inside).size }.reject { |_, count| count.zero? }
        end

        # @return [Array<Hash>] path: and documents: of the collection the work is within, nil for those that are too many
        def held
          above = FreeTags.owner(@under).prefix
          level = TagPath.depth(@under) + 1
          HTM.db.fetch(format(SQL, level:, own: level - TagPath.depth(above)), home: HTM::Namespace.home, under: @under, like: @like, known: Sequel.pg_array(@known, :text), few: FEW).all
        end

        # @param query [Query]
        # @param documents [Array<Integer>]
        # @return [Query] of these documents only, whatever else it says
        def self.only(query, documents)
          filter = Query::Filter.new(kind: :only, key: "", value: documents.join("-"))
          Query.new(**query.to_h.merge(filters: [ filter ], page: 1, sort: nil) { |name, own, more| name == :filters ? own + more : more })
        end
      end
    end
  end
end
