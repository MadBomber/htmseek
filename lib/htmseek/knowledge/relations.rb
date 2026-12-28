# frozen_string_literal: true

module Htmseek
  module Knowledge
    # The typed relations that readings add up to, as rows for the view:
    # subject:, predicate:, object:, evidence: (how many articles), propositions:,
    # articles:, negated:
    module Relations
      module_function

      # @param readings [Array<Reading>]
      # @param cohort [Htmseek::Cohort, nil] of the domain
      # @return [Array<Hash>] those with most evidence first
      def of(readings, cohort) = resolve_directions(group(readings), cohort&.predicate)

      # Collapse repeated readings into one relation with its evidence count.
      def group(readings)
        readings.group_by(&:relation).map { |ends, same| row(ends, same) }.sort_by { -it[:evidence] }
      end

      # @param relation [Array] see Reading#relation
      # @param readings [Array<Reading>] all that say so
      # @return [Hash]
      def row(relation, readings)
        subject, predicate, object = relation
        articles = readings.map(&:article_id).uniq
        { subject:, predicate: predicate.to_s, object:, evidence: articles.size,
          propositions: readings.map(&:proposition_id).uniq, articles:, negated: readings.all?(&:negated) }
      end

      # When both A -> B and B -> A are read for the predicate of a cohort (one
      # that joins two of a kind, read from asymmetric wording), the direction is
      # unsafe: keep the one with clearly more evidence, drop both when it is a
      # tie. This is what stops "Down syndrome has phenotype partial DiGeorge"
      # from standing next to its own reverse.
      #
      # @param symmetric [String, nil] the predicate; nil: there is none
      def resolve_directions(relations, symmetric)
        unsure = relations.select { it[:predicate] == symmetric }
        relations - unsure.group_by { ends(it).minmax }.values.flat_map { unsafe(it) }
      end

      # @param directions [Array<Hash>] the relations of one pair, one for each direction read
      # @return [Array<Hash>] those to drop
      def unsafe(directions)
        _most, surest = directions.group_by { it[:evidence] }.max_by(&:first)
        surest.one? ? directions - surest : directions
      end

      # @return [Array(Integer, Integer)] ids of subject and object
      def ends(relation) = relation.values_at(:subject, :object)

      # Every predicate the domain knows, and how many relations have it
      #
      # @param wording [Htmseek::Relations] of the domain
      # @return [Array<Hash>]
      def predicates(relations, wording)
        counts = relations.map { it[:predicate] }.tally
        HTM::Domain.predicates.map { { **predicate(it, counts), label: wording.label(it.name) } }
      end

      # @param known [HTM::Domain::Predicate]
      def predicate(known, counts)
        name = known.name
        { name:, description: known.description, count: counts.fetch(name, 0),
          signatures: known.signatures.map { { subject: it.subject, object: it.object } } }
      end
      # @param wording [Htmseek::Relations] of the domain
      # @return [Hash] how the relations were made, how that was tried, and how many there are
      def precision(relations, wording)
        { note: METHOD_NOTE, tried: wording.tried, readable: wording.cues.any?, typed: relations.sum { it[:evidence] }, relations: relations.size }
      end
    end
  end
end
