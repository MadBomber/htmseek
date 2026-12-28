# frozen_string_literal: true

module Htmseek
  module Caretakers
    # What is particular to the cases of each team
    module Kinds
      module_function

      # @param slug [String] the team
      # @param kase [Hash] as Team#pending returned it
      # @return [Kind]
      def of(slug, kase) = named(slug).new(kase)

      # @return [Class]
      def named(slug) = TEAMS.fetch(slug, Kind)

      # One case, and in class methods what is true for all cases of its team
      class Kind
        class << self
          # @param rows [Array<Hash>] of Team#pending
          # @return [Array<Hash>] the ones to look at first come first
          def ordered(rows) = rows

          # @return [Array<Float>, nil] how far each memory is from the one most like it; nil when the team does not measure that
          def distances(_rows) = nil

          # @return [Boolean] whether the team changes something even where it asks no robot
          def acts_alone? = false
        end

        # @return [Hash]
        attr_reader :kase

        def initialize(kase) = @kase = kase

        # In a few words, why these are together
        def why = "A new memory about someone who has a profile"

        # @return [Float, nil] how alike the two are, for the drawing; nil when HTM does not say
        def alike = nil

        # @return [Boolean] whether HTM would act without a robot
        def sure? = false

        # @return [Array] the two things of a pair: ids of entities or names of tags
        def ends = kase.values_at(:a, :b)

        # @return [Array<Integer>] the memories the case is about
        def nodes = []

        # @return [Array<Integer>] those of them that the team may retire
        def retirable = []

        # The things of the case as the database has them now, to tell whether they
        # changed. Dataset would not do: it was read when the app was started.
        #
        # @return [Array]
        def stored = HTM::Models::Node.where(id: nodes).order(:id).select_map(%i[id content content_hash updated_at epistemic_status])

        # @return [Integer] fewer sides mean that something is gone
        def sides_needed = 2

        # @param sides [Array<Hash>] what is still there of the case
        # @return [Hash, nil] the case as the page shows it (see Cases#show)
        def shown(key, sides)
          { key:, why:, alike:, sides:, sure: sure? } if sides.size >= sides_needed
        end

        # @param sources [Set<Integer>] memories that have propositions
        # @return [Hash, nil] the case without what could only end in retiring one of these; nil when nothing is left
        def without(_sources) = kase

        private

        # HTM compares groups of three letters, so two different names can score 100%
        def spelled
          share = kase[:similarity].to_f
          share > 0.99 ? "Spelled almost the same" : "Spelled #{Words.percent(share)} alike"
        end
      end

      # Of the tag curator
      class TagPair < Kind
        def why    = spelled
        def alike  = kase[:similarity]&.to_f
        def stored = HTM::Models::Tag.where(name: ends).order(:id).select_map(%i[id name vocabulary_term_id])
      end

      # Of the entity curator
      class EntityPair < Kind
        def self.acts_alone? = true

        def why
          return "One identifier" if kase[:same_identifier]

          kase[:contained] ? "One name is part of the other" : spelled
        end

        def alike  = kase[:similarity]&.to_f
        def sure?  = !HTM::Robots::Teams::EntityCurator.obvious_rule(kase).nil?
        def stored = HTM::Models::Entity.with_ids(ends).order(:id).select_map(%i[id name entity_type merged_into_id updated_at])
      end

      # Of the consolidator
      class MemoryPair < Kind
        class << self
          # The most alike first; HTM lists the newest memory first. Two
          # memories that are nearest to each other are one case, not two.
          def ordered(rows) = rows.uniq { it.values_at(:node_id, :other_id).compact.sort }.sort_by { it[:distance].to_f }
          def distances(rows) = rows.filter_map { it[:distance]&.to_f }
        end

        def why       = "#{Words.percent(alike)} alike in meaning"
        def alike     = 1 - kase[:distance].to_f
        def nodes     = kase.values_at(:node_id, :other_id).compact
        def retirable = nodes

        # The pair goes when both are such memories
        def without(sources) = (kase unless kase[:other_id] && nodes.all? { sources.include?(it) })
      end

      # Of the contradiction detector
      class Group < Kind
        def why
          count = kase[:others].size
          count == 1 ? "Close in meaning, but not the same statement" : "#{count} memories close in meaning, but not the same statement"
        end

        def nodes = [ kase[:node_id], *kase[:others] ]
      end

      # Of the archivist
      class OldMemories < Kind
        def why       = "#{nodes.size} memories nobody asked for, all tagged #{kase[:tag]}"
        def nodes     = kase[:node_ids]
        def retirable = nodes

        # Only such memories go
        def without(sources)
          left = nodes.reject { sources.include?(it) }
          { **kase, node_ids: left } if left.any?
        end
      end

      # Of the profile keeper: a memory, and the profile it may change
      class ProfileNews < Kind
        def nodes         = [ kase[:node_id] ]
        def entity_id     = kase[:entity_id]
        def profile       = HTM::Profile.of(HTM::EntityLookup.find!(entity_id))
        def stored        = super + profile.entries.map { [ it.id, it.content ] }
        def sides_needed = 1
      end

      TEAMS = { "tag_curator" => TagPair, "consolidator" => MemoryPair, "contradiction_detector" => Group, "archivist" => OldMemories,
                "entity_curator" => EntityPair, "profile_keeper" => ProfileNews }.freeze
    end
  end
end
