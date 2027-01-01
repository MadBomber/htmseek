# frozen_string_literal: true

module Htmseek
  class Reader
    # What the drawer needs to know of the other documents of the collection: which they are,
    # by what they name and are filed under, and a line about each. All of it within its namespace.
    module Lookup
      SENTENCES = 1_000 # that are looked at for one name

      # Entities with all that were merged into them. root: the one that stands for them
      FAMILY = <<~SQL
        WITH RECURSIVE family(root, id) AS (
          SELECT id, id FROM entities WHERE id IN :entities AND namespace = :home
          UNION
          SELECT family.root, merged.id FROM entities merged JOIN family ON merged.merged_into_id = family.id WHERE merged.deleted_at IS NULL
        )
      SQL

      SQL = {
        # The documents that name each of them, in their text or in a sentence taken from it
        naming: <<~SQL,
          #{FAMILY}, naming AS (
            SELECT DISTINCT family.root, node.id FROM family
            JOIN node_entities mention ON mention.entity_id = family.id JOIN nodes node ON node.id = mention.node_id AND node.deleted_at IS NULL
          ), place AS (
            SELECT root, id FROM naming
            UNION
            SELECT naming.root, link.to_node_id FROM naming JOIN node_links link ON link.from_node_id = naming.id AND link.kind = 'derived_from'
          )
          SELECT DISTINCT place.root, version.document_id FROM place
          JOIN htmseek_pieces piece ON piece.node_id = place.id JOIN htmseek_versions version ON version.id = piece.version_id AND version.current
          JOIN htmseek_documents document ON document.id = version.document_id AND document.forgotten_at IS NULL
          ORDER BY version.document_id
        SQL
        # The sentences that name one of them, not the texts themselves
        said: <<~SQL,
          #{FAMILY} SELECT node.id, node.content AS text FROM nodes node
          WHERE node.deleted_at IS NULL AND node.namespace = :home AND node.id IN (SELECT node_id FROM node_entities WHERE entity_id IN (SELECT id FROM family))
            AND NOT EXISTS (SELECT 1 FROM htmseek_pieces piece WHERE piece.node_id = node.id)
        SQL
        # A tag's place in the tree: each level down to it, and the first of the tags that are there below it and beside it. Counted here and not
        # in Ruby, as one level may have tens of thousands. HTM counts by the document that a memory says.
        #   reached: how many of the levels down to the tag another one is at or below; so those below the tag reach all, those beside it all but one
        #   branch:  the nearest tag that is there, on the way from there to each of them. Any between it and that place are passed through
        around: <<~SQL,
          WITH tag AS MATERIALIZED (
            SELECT id, name, string_to_array(name, ':') AS levels, (SELECT count(*) FROM unnest(:paths) path WHERE name = path OR starts_with(name, path || ':')) AS reached
            FROM tags WHERE namespace = :home AND deleted_at IS NULL AND (name = :root OR starts_with(name, :root || ':'))
          ), filed AS MATERIALIZED (
            SELECT DISTINCT held.tag_id, (node.metadata ->> 'document_id')::bigint AS document FROM tag JOIN node_tags held ON held.tag_id = tag.id AND held.deleted_at IS NULL
            JOIN nodes node ON node.id = held.node_id AND node.deleted_at IS NULL WHERE node.metadata ? 'document_id'
          ), branch AS (
            SELECT DISTINCT ON (tag.id) tag.id, tag.reached, nearest.id AS top, nearest.name
            FROM tag CROSS JOIN LATERAL generate_series(tag.reached + 1, cardinality(tag.levels)) AS level
            JOIN tag nearest ON nearest.name = array_to_string(trim_array(tag.levels, cardinality(tag.levels) - level::int), ':')
            WHERE tag.reached >= cardinality(:paths) - 1 ORDER BY tag.id, level
          ), beside AS (
            SELECT reached, top, name, count(DISTINCT document) AS articles, count(*) FILTER (WHERE branch.id = top) AS own
            FROM branch JOIN filed ON filed.tag_id = branch.id GROUP BY reached, top, name
          ), listed AS (
            SELECT *, count(*) OVER (PARTITION BY reached) AS total, row_number() OVER (PARTITION BY reached ORDER BY own DESC, name COLLATE "C") AS place FROM beside
          ), furthest AS (
            SELECT max(reached) AS reached FROM tag JOIN filed ON filed.tag_id = tag.id GROUP BY document
          )
          SELECT 'path' AS list, (SELECT id FROM tag WHERE name = level.path) AS id, level.path AS name, NULL AS total, level.place,
                 (SELECT count(*) FROM furthest WHERE reached >= level.place) AS articles
          FROM unnest(:paths) WITH ORDINALITY AS level (path, place)
          UNION ALL
          SELECT CASE reached WHEN cardinality(:paths) THEN 'children' ELSE 'siblings' END, top, name, total, place, articles FROM listed WHERE place <= :most
          ORDER BY list, place
        SQL
        # How many documents are filed under each of some tags, or below it
        filed: <<~SQL
          SELECT asked.name, count(DISTINCT node.metadata -> 'document_id') AS documents FROM unnest(:names) AS asked(name)
          JOIN tags tag ON tag.namespace = :home AND tag.deleted_at IS NULL AND (tag.name = asked.name OR starts_with(tag.name, asked.name || ':'))
          JOIN node_tags held ON held.tag_id = tag.id AND held.deleted_at IS NULL JOIN nodes node ON node.id = held.node_id AND node.deleted_at IS NULL
          GROUP BY asked.name
        SQL
      }.freeze

      module_function

      # @return [Integer] documents that are in the memory
      def size = held.distinct.select(:document_id).count

      # @param pieces [Array<Integer>] of texts
      # @return [Hash{Integer => Array<Integer>}] piece => the documents that have it, the first one first
      def documents_with(pieces) = held.where(node_id: pieces).order(:document_id).select_map(%i[node_id document_id]).group_by(&:first).transform_values { |rows| rows.map(&:last) }

      # @param sentences [Array<Integer>] what may be taken from a text; the texts themselves are left out
      # @return [Hash{Integer => Array<Integer>}] sentence => the documents it was taken from, the first one first
      def documents_saying(sentences)
        there = HTM::Models::Node.where(id: sentences).select(:id)
        links = HTM::Models::NodeLink.of_kind(:derived_from).where(from_node_id: there).select_hash_groups(:from_node_id, :to_node_id)
        with  = documents_with(links.values.flatten.uniq)
        links.transform_values { |pieces| with.values_at(*pieces).compact.flatten.uniq.sort }.reject { |_, ids| ids.empty? }
      end

      # @param entities [Array<Integer>] none of them merged into another
      # @return [Hash{Integer => Array<Integer>}] each with the documents that name it
      def documents_naming(entities) = entities.empty? ? {} : ask(SQL[:naming], entities:).to_hash_groups(:root, :document_id)

      # @param entity [Integer]
      # @return [Array<Hash>] id: and text: of the first SENTENCES that name it
      def sentences_naming(entity) = ask(SQL[:said], entities: [ entity ]).from_self.order(:id).limit(SENTENCES).all

      # @param entity [Integer]
      # @return [Integer] all sentences that name it
      def count_naming(entity) = ask(SQL[:said], entities: [ entity ]).count

      # @param entity [Integer]
      # @return [Array<String>] other ways to write its name
      def aliases(entity)
        family = "#{FAMILY} SELECT DISTINCT ON (other.alias) other.alias, other.id FROM entity_aliases other JOIN family ON family.id = other.entity_id"
        ask(family, entities: [ entity ]).order(:id).from_self.order(:id).select_map(:alias)
      end

      # @param ids [Array<Integer>] of documents
      # @return [Hash{Integer => Hash}] in that order, see Briefs.article; without those that are not there
      def briefs(ids)
        described = Described.new
        rows = Graph::Rows::LIVE[HTM.db, HTM::Namespace.home].where(id: ids).select(:id, :kind, :title, :date, :facets, :details).as_hash(:id)
        rows.slice(*ids).transform_values do |row|
          kind = row[:kind]
          { id: row[:id], name: row[:title], year: row[:date]&.year, venue: described.venue(kind, described.facets(Described::Row.new(**row.except(:id)))) }
        end
      end

      # The sentences with the closest embeddings, from the links HTM keeps
      #
      # @param id [Integer] of a sentence
      # @return [Hash{Integer => Float}] others in either direction, the closest first
      def alike(id, limit: 50)
        links = HTM.db[:node_relationships].where(origin: "embedding_similarity").where(Sequel.|({ source_id: id }, { target_id: id }))
        ranked = links.reverse(:weight).order_append(:id).limit(2 * limit).select_map(%i[source_id target_id weight])
        ranked.map { |source, target, weight| [ source == id ? target : source, weight ] }.uniq(&:first).to_h
      end

      # @param ids [Array<Integer>] of memories
      # @return [Hash{Integer => String}]
      def texts(ids) = HTM::Models::Node.where(id: ids).select_hash(:id, :content)

      # @param id [Integer]
      # @return [Dataset::Tag, nil] without its documents
      def tag(id)
        tags = Sequel[:tags]
        row  = HTM.db[:tags].left_join(:vocabulary_terms, id: :vocabulary_term_id).where(tags[:id] => id, tags[:namespace] => HTM::Namespace.home, tags[:deleted_at] => nil)
                  .select(tags[:name], :vocabulary).first
        Dataset::Tag.new(id:, **FreeTags.named([ row ]).first, article_ids: []) if row
      end

      # Where a tag is, and what is near it. A tag that no document has is not listed, unless one has a tag below it
      #
      # @param path [String] of a tag
      # @param most [Integer] tags of each list
      # @return [Hash{Symbol => Array<Hash>}] path: each level, the top first, children: and siblings: those with the most documents
      #   of their own first. Each with id: (nil where no tag is), name:, articles: that have it or one below it, and total: of its list
      def around(path, most:)
        paths = TagPath.levels(path)
        rows  = ask(SQL[:around], paths: Sequel.pg_array(paths, :text), root: paths.first, most:).to_hash_groups(:list)
        %i[path children siblings].to_h { |list| [ list, rows.fetch(list.to_s, []).map { it.slice(:id, :name, :articles, :total) } ] }
      end


      # @param paths [Array<String>] of tags
      # @return [Hash{String => Array<String>}] each that came with the documents => what is written at its levels
      def written(paths) = FreeTags::Names.of(paths)

      # @param names [Array<String>] paths of tags
      # @return [Hash{String => Integer}] path => documents that have it or one below it
      def filed(names) = names.empty? ? {} : ask(SQL[:filed], names: Sequel.pg_array(names, :text)).to_hash(:name, :documents)

      # The pieces of the current texts of the documents that are there
      def held = Graph::Rows::HELD[HTM.db, HTM::Namespace.home]

      def ask(sql, **given) = HTM.db.fetch(sql, **given, home: HTM::Namespace.home)
    end
  end
end
