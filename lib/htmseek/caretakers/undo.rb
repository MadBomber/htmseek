# frozen_string_literal: true

module Htmseek
  module Caretakers
    # Takes back what a decision did, where HTM can
    module Undo
      # What is done with the result of each action. The caches are cleared by
      # whoever asked for it (see Memory.forget_recalls).
      WAYS = {
        merge_entities:       ->(result) { HTM::Models::Entity.first(id: result[:merged]).unmerge! },
        supersede_node:       ->(result) { Undo.restore(**result.slice(:superseded, :valid_until)) },
        merge_nodes:          ->(result) { Undo.restore_all(result[:dropped]) },
        archive_nodes:        ->(result) { Undo.restore_all(result[:archived]) },
        remove_profile_entry: ->(result) { Memory.with { it.profile_restore(result[:removed]) } }
      }.freeze

      module_function

      # @param proposal [Proposals::Proposal] applied
      def take_back(proposal) = WAYS[proposal.action]&.call(proposal.result)

      # Retiring a memory ends its validity. What it was before is kept for .take_back
      #
      # @param decision [Rehearsal::Decision]
      # @return [Hash] for the result
      def before(decision)
        return {} unless decision.action == :supersede_node

        { valid_until: HTM.db[:nodes].where(id: decision.arguments[:stale_id].to_i).get(:valid_until) }
      end

      # Both or neither
      def restore(superseded:, valid_until:)
        db = HTM.db
        db.transaction do
          Memory.with { it.restore(superseded) }
          db[:nodes].where(id: superseded).update(valid_until:)
        end
      end

      # All or none
      def restore_all(ids) = HTM.db.transaction { Memory.with { |htm| ids.each { htm.restore(it) } } }
    end
  end
end
