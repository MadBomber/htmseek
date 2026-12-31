# frozen_string_literal: true

require "securerandom"

module Htmseek
  module Caretakers
    class Proposals
      # A case and what it is about, as it is now
      Look = Data.define(:team, :key, :case, :seen, :sides)

      # Finds a case for the robot
      class Lookup
        # @param queue [Queue]
        def initialize(queue) = @queue = queue

        # @return [Look]
        # @raise [Gone]
        def fresh(slug, key, dataset)
          kase = @queue.case(slug, key) or raise Gone, "This case is not on the list any more. Look again."
          seen  = Kinds.of(slug, kase).stored
          shown = Cases.new(dataset).show(slug, [ [ key, kase ] ]).first or raise Gone, "One of the two is gone. Look again."
          Look.new(team: slug, key:, case: kase, seen:, sides: shown[:sides])
        end
      end

      # Asks a team's robot about a case. Changes nothing (see Rehearsal).
      class Asker
        # One robot thinks at a time, whatever the collection: there is one model
        TURN = Mutex.new

        # @param lookup [Lookup]
        # @param settings [Hash] see Caretakers.settings
        # @param robots [#call] see Proposals
        def initialize(lookup, settings:, robots:)
          @lookup   = lookup
          @settings = settings
          @robots   = robots
        end

        # @return [Proposal, nil]
        # @raise [Busy, Gone]
        def ask(slug, key, dataset, &tell)
          ::ImportQueue.refusal&.then { raise Busy, it }
          raise Busy, "A robot is already thinking about a case. Wait until it has decided." unless TURN.try_lock

          begin
            propose(@lookup.fresh(slug, key, dataset), &tell)
          ensure
            TURN.unlock
          end
        end

        private

        # @param look [Look]
        # @return [Proposal, nil] nil when the robot decided nothing
        def propose(look, &tell)
          asked = look.to_h
          slug, key, kase, sides = asked.values_at(:team, :key, :case, :sides)
          tell.call(:case, { key: })
          started  = now
          said     = +""
          team     = watched_team(slug, said, tell)
          decision = team.rehearse(kase) or return
          Proposal.new(**asked, id: SecureRandom.hex(6), decision:, words: Words.describe(decision, sides), said: said.strip,
                       model: model(team), seconds: (now - started).round(1), state: "open", result: nil, at: Time.now)
        end

        # @return [String, nil] nil when no robot was needed
        def model(team) = (@settings[:model] if team.robot_needed?)

        # @param said [String] what the robot says is added to it
        def watched_team(slug, said, tell)
          note = lambda do |name, payload|
            said << payload[:text] if name == :text
            tell.call(name, payload)
          end
          factory = ->(team) { @robots.call(team, settings: @settings, &note) }
          HTM::Robots.team_class(slug).new(settings: @settings, robot_factory: factory).extend(Rehearsal::Team)
        end

        def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end
  end
end
