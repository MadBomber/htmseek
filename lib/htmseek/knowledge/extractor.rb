# frozen_string_literal: true

require_relative "rules"
require_relative "pair"

module Htmseek
  module Knowledge
    # Turns one proposition into typed triples. For each pair of entities it
    # names, it reads the wording between their mentions (Rules), decides which
    # is subject, checks the pair against negation and the cohort wording (Pair),
    # and keeps the reading only when HTM::Domain allows those two types to join
    # by that predicate.
    #
    # It takes mentions as plain data, so it is tested without a database:
    #   Mention.new(entity_id:, type:, surface:, at:)   # at: character offset
    #
    # +allows+ is injected (defaults to HTM::Domain.allows?) so a test can pass
    # its own predicate table.
    class Extractor
      Mention = Knowledge::Mention

      # A read relation: subject and object are entity ids.
      Triple = Data.define(:subject_id, :subject_type, :predicate, :object_id, :object_type, :negated, :cue_text) do
        # @param roles [Array(Mention, Mention)] subject and object
        # @param pair [Pair] whose wording says so, or denies it
        # @return [Triple]
        def self.read(roles, predicate, pair)
          subject, object = roles
          between = pair.between
          new(subject_id: subject.entity_id, subject_type: subject.type, predicate:,
              object_id: object.entity_id, object_type: object.type, negated: Rules.negated?(between), cue_text: between.strip)
        end

        # @return [Array(Integer, Integer)] ids of subject and object
        def ends = [ subject_id, object_id ]
      end

      DEFAULT_ALLOWS = ->(subject, predicate, object) { HTM::Domain.allows?(subject, predicate, object) }

      # Entities that are controls or bare group labels, never a real subject.
      SKIP_SUBJECT = /\A(?:placebo|control|usual care|saline|vehicle|sham)\b/i

      # @param allows [#call] call(subject_type, predicate, object_type) -> Boolean
      def initialize(allows: DEFAULT_ALLOWS) = (@allows = allows)

      # Reads every triple a proposition supports.
      #
      # @param text [String] the proposition, as written
      # @param mentions [Array<Mention>] its entity mentions (any order)
      # @return [Array<Triple>] one per entity pair the wording and the domain
      #   both accept; a pair with no clear reading yields nothing
      def triples(text, mentions)
        kept = one_per_entity(mentions).sort_by { it.at || 0 }
        pairs = kept.combination(2).map { |first, second| Pair.new(text:, first:, second:) }
        pairs.select(&:readable?).filter_map { read_pair(it) }
      end

      private

      # A proposition may name one entity several times; keep its first mention.
      def one_per_entity(mentions)
        mentions.group_by(&:entity_id).map { |_id, group| group.min_by(&:at) }
      end

      # @return [Triple, nil]
      def read_pair(pair) = read_cohort(pair) || read_cue(pair)

      # A disease named as the people studied has the other disease as a
      # finding; the cohort wording settles the direction with no cue needed.
      #
      # @return [Triple, nil]
      def read_cohort(pair)
        roles = pair.cohort
        Triple.read(roles, :has_phenotype, pair) if roles && allowed?(roles, :has_phenotype)
      end

      # The first cue between the two that gives a subject and a predicate the
      # domain accepts
      #
      # @return [Triple, nil]
      def read_cue(pair)
        roles = pair.roles
        match = Rules.read(pair.between).find { acceptable?(roles[it.subject], it.predicate) }
        Triple.read(roles[match.subject], match.predicate, pair) if match
      end

      def acceptable?(roles, predicate) = !SKIP_SUBJECT.match?(roles.first.surface) && allowed?(roles, predicate)

      def allowed?(roles, predicate)
        subject, object = roles.map(&:type)
        @allows.call(subject, predicate, object)
      end
    end
  end
end
