# frozen_string_literal: true

module Htmseek
  module Caretakers
    class Proposals
      # state: open, applied, dismissed or undone. seen: the case's things as they were stored when the robot was asked.
      Proposal = Data.define(:id, :team, :key, :case, :seen, :sides, :decision, :words, :said, :model, :seconds, :state, :result, :at) do
        # As the page gets it
        def to_h
          { id:, team:, key:, sides:, said:, model:, seconds:, state:, at: at.iso8601, action:, arguments: decision.arguments, **words }
        end

        def action = decision.action
        def open?  = state == "open"

        # @return [Boolean] whether it was applied and the page can take it back (Account: back)
        def undoable? = state == "applied" && words[:back]

        # @return [Boolean] whether the things of the case are as the robot saw them
        def current? = Kinds.of(team, self.case).stored == seen

        # Does what was decided
        #
        # @param settings [Hash] see Caretakers.settings
        # @return [Proposal] applied
        # @raise [ArgumentError] when HTM refuses it
        def carry_out(settings)
          before = Undo.before(decision)
          result = HTM::Robots.team_class(team).new(settings:).extend(Rehearsal::Doing).carry_out(self.case, decision)
          with(state: "applied", result: { **result, **before }, at: Time.now)
        end

        # What is gone after the change, and the teams that may have it on their list
        #
        # @return [Array(Array<String>, Array)]
        def retired
          case action
          when :merge_tags     then [ %w[tag_curator], [ decision.arguments[:from] ] ]
          when :merge_entities then [ %w[entity_curator], [ result[:merged] ] ]
          when :merge_nodes    then [ MEMORY_TEAMS, result[:dropped] ]
          when :supersede_node then [ MEMORY_TEAMS, [ result[:superseded] ] ]
          when :archive_nodes  then [ MEMORY_TEAMS, result[:archived] ]
          else [ [], [] ]
          end
        end
      end

      MEMORY_TEAMS = %w[consolidator contradiction_detector].freeze
    end
  end
end
