# frozen_string_literal: true

module Htmseek
  module Caretakers
    # What the robots proposed, and what was done with it. Kept in memory:
    # a proposal is as old as the look at the case it came from.
    class Proposals
      # A robot is at work; one at a time, as there is one model
      Busy = Class.new(StandardError)
      # The page asks for something that is not there, or not any more
      Gone = Class.new(StandardError)

      # @param queue [Queue]
      # @param settings [Hash] see Caretakers.settings
      # @param robots [#call] builds the robot for a team and tells the block what it does; a test seam
      # @param dataset [#call]
      def initialize(queue:, settings:, robots: Caretakers.method(:robot), dataset: -> { Dataset.current })
        @queue    = queue
        @settings = settings
        @asker    = Asker.new(Lookup.new(queue, dataset), settings:, robots:)
        @list     = List.new
      end

      # @return [Array<Hash>] newest first
      def list(state) = @list.in_state(state).map(&:to_h)

      # @return [Hash{String => String}] key of a case => id of its open proposal
      def open_ids = @list.open_ids

      # Asks the team's robot. Changes nothing (see Rehearsal).
      #
      # @param slug [String]
      # @param key [String] see Queue.key
      # @yieldparam name [Symbol] :case, then what Caretakers.robot tells
      # @yieldparam payload [Hash]
      # @return [Hash, nil] the proposal; nil when the robot decided nothing
      # @raise [Busy, Gone]
      def ask(slug, key, &) = @asker.ask(slug, key, &)&.then { @list.add(it).to_h }

      # Does what was proposed
      #
      # @return [Hash] the proposal, applied
      # @raise [Gone] when it is not open, or its things have changed since
      # @raise [ArgumentError] when HTM refuses it
      def apply(id)
        @list.synchronize do
          proposal = @list.open!(id)
          raise Gone, "Something in this case has changed since the robot looked at it. Ask again." unless proposal.current?

          @list.put(carry_out(proposal)).to_h
        end
      end

      # Drops a proposal. The case stays on the list.
      def dismiss(id) = @list.synchronize { @list.put(@list.open!(id).with(state: "dismissed")).to_h }

      # Takes back what was applied, where HTM can
      #
      # @return [Hash] the proposal
      # @raise [Gone, HTM::Error]
      def undo(id)
        @list.synchronize do
          proposal = @list[id]
          raise Gone, "There is nothing to undo." unless proposal&.undoable?

          Undo.take_back(proposal)
          @list.put(proposal.with(state: "undone")).to_h
        end
      end

      private

      # @return [Proposal] applied
      def carry_out(proposal)
        applied = proposal.carry_out(@settings)
        @queue.close(applied.team, applied.case)
        @queue.retire(*applied.retired)
        applied
      end
    end
  end
end

%w[proposal proposal_list asker undo].each { require_relative "caretakers/#{it}" }
