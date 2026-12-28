# frozen_string_literal: true

require_relative "health_coverage"
require_relative "health_storage"

module Htmseek
  module Health
    # The numbers behind the findings, all about the namespace the work is
    # within, except storage and namespaces. Reads only.
    class Numbers
      ASKED = 25 # memories for which the index of the vectors is asked

      # @param db [Sequel::Database]
      # @param spaces [Array<String>] the namespaces of the collection
      # @param lists [Lists] of its domain
      def initialize(db = HTM.db, spaces: [ HTM::Namespace.home ], lists: Lists.none)
        @db     = db
        @spaces = spaces
        @lists  = lists
      end

      # @return [Hash{Symbol => Object}]
      def read
        { hygiene:, identifiers:, authorities:, vocabulary:, coverage:, embeddings:, index: { sees: index_sees? }, epistemics: count_by(:epistemic_status),
          rooted:, times: count_by(:time_source), merged: HTM::Models::Entity.merged.count, storage:, namespaces: }
      end

      # @return [Hash{String => Integer}] records of each authority of the domain, by its title
      def authorities = @lists.titled(HTM::Authority.stored)

      def hygiene
        scanned, candidates = HTM::Hygiene.audit.values_at(:scanned, :candidates)
        secrets, noise = candidates.partition { it[:action] == :review }
        { scanned:, noise: noise.size, secrets: secrets.size }
      end

      # could: entities without an identifier whose name an authority knows for one thing
      def identifiers
        entities = HTM::Models::Entity.canonical.select_map(%i[id name entity_type])
        known    = identified(entities.map(&:first))
        records  = authorities.values.sum
        { entities: entities.size, known: known.size, could: records.zero? ? 0 : matching(entities, known), records: }
      end

      # @param ids [Array<Integer>] entities
      # @return [Set<Integer>] those with an identifier
      def identified(ids) = @db[:entity_identifiers].distinct.where(entity_id: ids).select_map(:entity_id).to_set

      # same: tags the model made whose last word is a term's name; filed: tags that are terms
      def vocabulary
        tags  = @db[:tags].where(deleted_at: nil, namespace: HTM::Namespace.home)
        own   = tags.where(vocabulary_term_id: nil).select_map(:name)
        known = term_names
        { title: @lists.title, own: own.size, same: own.count { known.include?(it.split(":").last.tr("-", " ")) },
          terms: @db[:vocabulary_terms].where(vocabulary: @lists.names).count, filed: tags.exclude(vocabulary_term_id: nil).count }
      end

      # @return [Set<String>] every name of a term, in small letters
      def term_names
        lists = @lists.names
        return Set.new if lists.empty?

        @db.fetch("SELECT DISTINCT lower(name) AS name FROM vocabulary_terms, unnest(names || label) AS name WHERE vocabulary IN ?", lists).select_map(:name).to_set
      end

      def coverage = Coverage.read(@db, @lists.title)

      def embeddings
        profiles = @db.fetch(<<~SQL, HTM::Namespace.home).all
          SELECT metadata->'enrichment'->'embedding'->>'model' AS model, metadata->'enrichment'->'embedding'->>'prefix' AS prefix, count(*) AS count
          FROM nodes WHERE deleted_at IS NULL AND embedding IS NOT NULL AND namespace = ? GROUP BY 1, 2 ORDER BY 3 DESC
        SQL
        { with: profiles.sum { it[:count] }, stale: HTM::EmbeddingProfile.stale.count, profiles: }
      end

      # @return [Boolean] whether the index of the vectors finds what is there, by the newest memories
      def index_sees?
        newest = @db[:nodes].where(deleted_at: nil, namespace: HTM::Namespace.home).exclude(embedding: nil).order(Sequel.desc(:id)).limit(ASKED)
        Memory::VectorIndex.sees?(newest.select_map(:id))
      end

      # Propositions whose article is still there
      def rooted
        @db.get(Sequel.lit(<<~SQL, HTM::Namespace.home))
          (SELECT count(DISTINCT p.id) FROM nodes p JOIN node_links l ON l.from_node_id = p.id AND l.kind = 'derived_from'
           JOIN nodes a ON a.id = l.to_node_id AND a.deleted_at IS NULL
           WHERE p.epistemic_status = 'extracted' AND p.deleted_at IS NULL AND p.namespace = ?)
        SQL
      end

      def storage = Storage.read(@db)

      # @return [Array<Hash>] { name:, memories:, forgotten: }
      def namespaces
        rows = @db[:nodes].where(namespace: @spaces).select_group(:namespace).select_append { [ count(:id).as(:all), count(:deleted_at).as(:forgotten) ] }.order(Sequel.desc(:all))
        rows.map { it.values_at(:namespace, :all, :forgotten) }.map { |name, all, forgotten| { name:, memories: all - forgotten, forgotten: } }
      end

      private

      # @param entities [Array<Array(Integer, String, String)>] id, name and type
      # @param known [Set<Integer>] ids to leave out
      # @return [Integer] entities whose name an authority knows for one thing
      def matching(entities, known)
        entities.count { |id, name, type| !known.include?(id) && HTM::AuthorityMatch.new([ name ], type:).any? }
      end

      def count_by(column)
        @db[:nodes].where(deleted_at: nil, namespace: HTM::Namespace.home).group_and_count(column).to_hash(column, :count)
      end
    end
  end
end
