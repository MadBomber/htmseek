# frozen_string_literal: true

module Htmseek
  module Memory
    # How often the sweep asked again for a step that no model had answered for. A text that is too long for
    # a model looks the same as a model that is away, and would be tried every day for ever.
    module Tries
      MOST = 3

      module_function

      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @return [Array<Array(Integer, Symbol)>] those that may be tried once more. That is counted.
      def another(pairs)
        tries = Sequel[:htmseek_tries][:tries]
        rows  = table.insert_conflict(target: %i[node_id step], update: { tries: tries + 1 }, update_where: tries < MOST).returning(:tries)
        pairs.select { |node_id, step| rows.insert(node_id:, step: step.to_s).any? }
      end

      # The step was done, or a person has it done again
      #
      # @param node_ids [Array<Integer>]
      # @param step [Symbol]
      # @return [Integer]
      def forget(node_ids, step) = table.where(node_id: node_ids, step: step.to_s).delete

      def table = HTM.db[:htmseek_tries]
    end
  end
end
