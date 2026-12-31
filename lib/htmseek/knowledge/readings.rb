# frozen_string_literal: true

require_relative "extractor"

module Htmseek
  module Knowledge
    # A triple plus where it was read, kept for evidence.
    # spans: surface and offset of the subject and of the object
    Reading = Data.define(:subject_id, :object_id, :predicate, :negated, :proposition_id, :article_id, :spans) do
      # @param triple [Extractor::Triple]
      # @param proposition [Htmseek::Dataset::Proposition]
      # @param spans [Hash{Integer => Hash}] of each entity the proposition names
      # @return [Reading]
      def self.of(triple, proposition, spans)
        new(**triple.to_h.slice(:subject_id, :object_id, :predicate, :negated),
            proposition_id: proposition.id, article_id: proposition.article_id, spans: spans.values_at(*triple.ends))
      end

      # @return [Array] what it says, whoever says it: subject, predicate, object
      def relation = [ subject_id, predicate, object_id ]

      # @param dataset [Htmseek::Dataset]
      # @return [Hash] the sentence with the two mentions marked, and its article
      def sentence(dataset)
        subject, object = spans
        { proposition: proposition_id, article: article_id, text: dataset.proposition(proposition_id)&.text, subject:, object:, negated: }
      end
    end

    # Reads the propositions of a dataset
    class Readings
      # @param dataset [Htmseek::Dataset]
      # @return [Array<Reading>] all there are, in the order of the propositions
      def self.of(dataset) = new(dataset, mention_rows(HTM.db, dataset.propositions.map(&:id))).all

      # The mention rows (surface text and offset) of each proposition, from
      # node_entities. Read-only; Dataset does not carry offsets.
      #
      # @return [Hash{Integer => Array<Hash>}]
      def self.mention_rows(db, proposition_ids)
        db[:node_entities].where(node_id: proposition_ids)
                          .select(:node_id, :entity_id, :surface_text, :start_offset)
                          .all.group_by { it[:node_id] }
      end

      # @param rows [Hash{Integer => Array<Hash>}] see .mention_rows
      def initialize(dataset, rows, extractor: Extractor.new(dataset.domain.relations))
        @dataset   = dataset
        @rows      = rows
        @extractor = extractor
      end

      def all = @dataset.propositions.flat_map { read(it) }

      # @return [Array<Reading>] of one proposition
      def read(proposition)
        mentions = mentions_of(proposition.id)
        spans    = mentions.to_h { [ it.entity_id, { surface: it.surface, at: it.at } ] }
        @extractor.triples(proposition.text, mentions).map { Reading.of(it, proposition, spans) }
      end

      # The mentions of a proposition as the Extractor wants them. An entity
      # merged into another is read as the survivor.
      #
      # @return [Array<Mention>]
      def mentions_of(proposition_id)
        @rows.fetch(proposition_id, []).filter_map do |row|
          entity_id, surface, at = row.values_at(:entity_id, :surface_text, :start_offset)
          entity = @dataset.entity(entity_id)
          Mention.new(entity_id: entity.id, type: entity.type, surface:, at: at || 0) if entity
        end
      end
    end
  end
end
