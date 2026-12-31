# frozen_string_literal: true

module Htmseek
  module Memory
    # Whether the relations of a memory were looked for. HTM leaves no stamp for that step, and asks for it
    # twice: after the embedding, and after the entities. So each time is counted, and a job that
    # began before the last one was asked for does not count for that one.
    module Relations
      module_function

      # Before a job goes into the queue
      #
      # @param node_id [Integer]
      # @return [void]
      def asked(node_id)
        note(HTM.db[:nodes].where(id: node_id).select(:id), update: { asked: Sequel[:htmseek_relations][:asked] + 1 })
      end

      # Around a job that is done. HTM does nothing for a memory that is forgotten, and does not say so:
      # that does not count, whether it was forgotten before the job or during it.
      #
      # @return [Object] of the block
      def doing(node_id)
        mine  = table.where(node_id: HTM.db[:nodes].where(id: node_id, deleted_at: nil).select(:id))
        began = mine.get(:asked)
        yield.tap { mine.update(done: Sequel.function(:greatest, :done, began)) }
      end

      # What was asked for and is not done counts for nothing any more: a job that is at work found the
      # memory forgotten, perhaps, and does not say so
      #
      # @param node_ids [Array<Integer>]
      # @return [void]
      def anew(node_ids) = table.where(node_id: node_ids).where { asked > done }.update(asked: Sequel[:asked] + 1)

      # Takes it that they were looked for, where nothing is known of it
      #
      # @param nodes [Sequel::Dataset] of ids
      # @return [void]
      def known(nodes) = note(nodes, done: 1)

      # @return [Sequel::Dataset] ids of the memories with which there is nothing to do
      def found = table.where { asked <= done }.select(:node_id)

      def table = HTM.db[:htmseek_relations]

      def note(nodes, done: 0, update: nil)
        rows = table.insert_conflict(target: :node_id, **(update ? { update: } : {}))
        rows.insert(%i[node_id done], nodes.from_self.select(:id, done))
      end
    end
  end
end
