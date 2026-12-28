# frozen_string_literal: true

module Htmseek
  module Memory
    # How often the sweep asked again for a step, for one of two reasons:
    #
    # tries - no model had answered for it. A text that is too long for a model looks the same as a model that is away.
    # lost  - its job was lost. One that kills its worker looks the same as one that somebody stopped.
    #
    # Both would be asked for every day for ever.
    module Tries
      MOST    = 3
      REASONS = %i[tries lost].freeze

      module_function

      # @param pairs [Array<Array(Integer, Symbol)>] memory and step, each once
      # @param reason [Symbol] of REASONS
      # @return [Array<Array(Integer, Symbol)>] those that may be tried once more. That is counted.
      def another(pairs, reason = :tries)
        return [] if pairs.empty?

        count = Sequel[:htmseek_tries][reason]
        first = REASONS.map { it == reason ? 1 : 0 }
        rows  = table.insert_conflict(target: %i[node_id step], update: { reason => count + 1 }, update_where: count < MOST).returning(:node_id, :step)
        more  = rows.insert([ :node_id, :step, *REASONS ], HTM.db.values(pairs.map { |node_id, step| [ node_id, step.to_s, *first ] }))
        pairs & more.map { [ it[:node_id], it[:step].to_sym ] }
      end

      # Of those that .another counted, the ones for which no job got into the queue
      #
      # @param pairs [Array<Array(Integer, Symbol)>]
      # @param reason [Symbol] of REASONS
      # @return [Integer]
      def take_back(pairs, reason)
        return 0 if pairs.empty?

        counted = Sequel[reason]
        table.where(%i[node_id step] => pairs.map { |node_id, step| [ node_id, step.to_s ] }).where { counted > 0 }.update(reason => counted - 1)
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
