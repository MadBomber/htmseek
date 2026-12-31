# frozen_string_literal: true

module Htmseek
  module Caretakers
    class Proposals
      # The proposals so far, for several threads
      class List
        def initialize
          @all   = {}
          @guard = Monitor.new
        end

        # Lets no other thread at the list while the block runs
        def synchronize(&) = @guard.synchronize(&)

        # @return [Array<Proposal>] newest first
        def in_state(state) = synchronize { @all.values.select { it.state == state }.reverse }

        # @return [Hash{String => String}] key of a case => id of its open proposal
        def open_ids = in_state("open").reverse.to_h { [ it.key, it.id ] }

        # @return [Proposal, nil]
        def [](id) = @all[id]

        # @raise [Gone]
        def open!(id)
          proposal = @all[id]
          proposal&.open? ? proposal : raise(Gone, "This proposal is not open any more.")
        end

        # Takes a new one, in place of an open one about the same case
        #
        # @return [Proposal]
        def add(proposal)
          key = proposal.key
          synchronize do
            @all.reject! { |_id, old| old.key == key && old.open? }
            put(proposal)
          end
        end

        # @return [Proposal]
        def put(proposal) = @all[proposal.id] = proposal
      end
    end
  end
end
