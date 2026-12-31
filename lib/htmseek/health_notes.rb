# frozen_string_literal: true

module Htmseek
  module Health
    # What the robots wrote down about a collection: the memories in its other namespace
    class Notes
      # Where a note's metadata may name what it rests on. Links between
      # memories stay within a namespace, and the articles are in another.
      EVIDENCE = %w[memory_ids evidence article_ids].freeze

      # @param namespace [String] see ::Collection#answers_namespace
      def initialize(namespace) = @namespace = namespace

      # @param dataset [Dataset]
      # @return [Array<Hash>] newest first, forgotten ones included
      def all(dataset, db = HTM.db)
        rows  = db[:nodes].where(namespace: @namespace).reverse(:created_at).limit(200)
                          .select(:id, :content, :metadata, :epistemic_status, :confidence, :created_at, :deleted_at).all
        links = derived_from(rows, db)
        rows.map { |row| note(row, links.fetch(row[:id], []), dataset) }
      end

      # @param rows [Array<Hash>] of nodes
      # @return [Hash{Integer => Array<Integer>}] the memories each was derived from
      def derived_from(rows, db)
        db[:node_links].where(from_node_id: rows.map { it[:id] }, kind: "derived_from").select_map(%i[from_node_id to_node_id])
                       .group_by(&:first).transform_values { it.map(&:last) }
      end

      # @param row [Hash] of nodes
      # @param linked [Array<Integer>] memories it is linked to as evidence
      # @return [Hash]
      def note(row, linked, dataset)
        meta     = row[:metadata].to_h
        evidence = (linked + named(meta)).uniq.filter_map { Life.memory(dataset, it) }.uniq { it[:id] }
        question = meta["question"]
        { id: row[:id], text: row[:content].delete_prefix(question.to_s).strip, question:, why: meta["reasoning"], page: meta["page"],
          status: HTM::Epistemics::WORDS.fetch(row[:epistemic_status]), confidence: row[:confidence]&.round(2),
          at: row[:created_at].iso8601, forgotten: !row[:deleted_at].nil?, evidence: }
      end

      # @return [Array<Integer>] ids of memories the metadata names
      def named(meta) = meta.values_at(*EVIDENCE).flat_map { Array(it) }.filter_map { Integer(it, exception: false) }

      # A soft delete; .restore undoes it
      #
      # @raise [HTM::NotFoundError] when it is none of these notes
      def forget(id)  = own { it.forget(id) }
      def restore(id) = own { it.restore(id) }

      def own(&) = Memory.with(namespace: @namespace, &)
    end
  end
end
