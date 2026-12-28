# frozen_string_literal: true

require_relative "health_coverage"
require_relative "health_storage"

module Htmseek
  module Health
    # The numbers behind the findings, all about the namespace the work is
    # within, except storage and namespaces. Reads only.
    class Numbers
      # @param db [Sequel::Database]
      # @param spaces [Array<String>] the namespaces of the collection
      def initialize(db = HTM.db, spaces: [ HTM::Namespace.home ])
        @db     = db
        @spaces = spaces
      end

      # @return [Hash{Symbol => Object}]
      def read
        { hygiene:, identifiers:, authorities: HTM::Authority.stored, vocabulary:, coverage:, embeddings:, epistemics: count_by(:epistemic_status),
          rooted:, times: count_by(:time_source), merged: HTM::Models::Entity.merged.count, storage:, namespaces: }
      end

      def hygiene
        scanned, candidates = HTM::Hygiene.audit.values_at(:scanned, :candidates)
        secrets, noise = candidates.partition { it[:action] == :review }
        { scanned:, noise: noise.size, secrets: secrets.size }
      end

      # could: entities without an identifier whose name an authority knows for one thing
      def identifiers
        entities = HTM::Models::Entity.canonical.select_map(%i[id name entity_type])
        known    = identified(entities.map(&:first))
        { entities: entities.size, known: known.size, could: matching(entities, known), records: @db[:authority_records].count }
      end

      # @param ids [Array<Integer>] entities
      # @return [Set<Integer>] those with an identifier
      def identified(ids) = @db[:entity_identifiers].distinct.where(entity_id: ids).select_map(:entity_id).to_set

      # same: tags the model made whose last word is a MeSH term's name
      def vocabulary
        tags = @db[:tags].where(deleted_at: nil, namespace: HTM::Namespace.home)
        own  = tags.where(vocabulary_term_id: nil).select_map(:name)
        names = @db.fetch("SELECT DISTINCT lower(name) AS name FROM vocabulary_terms, unnest(names || label) AS name").select_map(:name).to_set
        { own: own.size, same: own.count { names.include?(it.split(":").last.tr("-", " ")) }, terms: @db[:vocabulary_terms].count,
          mesh: tags.exclude(vocabulary_term_id: nil).count }
      end

      def coverage = Coverage.read(@db)

      def embeddings
        profiles = @db.fetch(<<~SQL, HTM::Namespace.home).all
          SELECT metadata->'enrichment'->'embedding'->>'model' AS model, metadata->'enrichment'->'embedding'->>'prefix' AS prefix, count(*) AS count
          FROM nodes WHERE deleted_at IS NULL AND embedding IS NOT NULL AND namespace = ? GROUP BY 1, 2 ORDER BY 3 DESC
        SQL
        { with: profiles.sum { it[:count] }, stale: HTM::EmbeddingProfile.stale.count, profiles: }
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
