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
    # The wording is that of a domain. +allows+ is injected (defaults to
    # HTM::Domain.allows?) so a test can pass its own predicate table.
    class Extractor
      Mention = Knowledge::Mention

      # A read relation: subject and object are entity ids.
      Triple = Data.define(:subject_id, :subject_type, :predicate, :object_id, :object_type, :negated, :cue_text) do
        # @param roles [Array(Mention, Mention)] subject and object
        # @param between [String] the wording that says so, or denies it
        # @return [Triple]
        def self.read(roles, predicate, between, negated)
          subject, object = roles
          new(subject_id: subject.entity_id, subject_type: subject.type, predicate:,
              object_id: object.entity_id, object_type: object.type, negated:, cue_text: between.strip)
        end

        # @return [Array(Integer, Integer)] ids of subject and object
        def ends = [ subject_id, object_id ]
      end

      DEFAULT_ALLOWS = ->(subject, predicate, object) { HTM::Domain.allows?(subject, predicate, object) }

      # @param relations [Htmseek::Relations] of the domain
      # @param allows [#call] call(subject_type, predicate, object_type) -> Boolean
      def initialize(relations, allows: DEFAULT_ALLOWS)
        @rules  = Rules.new(relations)
        @allows = allows
      end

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

      # Two names of one kind, one of them named as those who were studied: the
      # other is a finding, and the wording settles the direction with no cue needed.
      #
      # @return [Triple, nil]
      def read_cohort(pair)
        cohort    = @rules.cohort or return
        predicate = cohort.predicate.to_sym
        roles     = pair.studied(cohort)
        triple(roles, predicate, pair) if roles && allowed?(roles, predicate)
      end

      # The first cue between the two that gives a subject and a predicate the
      # domain accepts
      #
      # @return [Triple, nil]
      def read_cue(pair)
        roles = pair.roles
        match = @rules.read(pair.between).find { acceptable?(roles[it.subject], it.predicate) }
        triple(roles[match.subject], match.predicate, pair) if match
      end

      def triple(roles, predicate, pair) = pair.between.then { Triple.read(roles, predicate, it, @rules.negated?(it)) }

      def acceptable?(roles, predicate) = !@rules.no_subject?(roles.first.surface) && allowed?(roles, predicate)

      def allowed?(roles, predicate)
        subject, object = roles.map(&:type)
        @allows.call(subject, predicate, object)
      end
    end
  end
end
