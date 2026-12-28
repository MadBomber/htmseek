# frozen_string_literal: true

require_relative "tools"

module Htmseek
  module Crew
    # The robots that are at work now, and whether the rest of them need to begin
    class Shift
      # @param lock [#synchronize] of the run
      def initialize(lock)
        @lock    = lock
        @robots  = {}
        @stopped = false
        @trouble = nil
      end

      # @return [StandardError, nil] why a robot could not go on
      attr_reader :trouble

      def any?     = @robots.any?
      def stopped? = @stopped
      # Whether the rest of the crew need not begin
      def over?    = stopped? || !@trouble.nil?

      # A robot could not go on: neither can the run
      def trouble!(error) = @trouble = error

      # Knows the robot while it works, so that #stop! can reach it. The thread is
      # interrupted only inside the block.
      def during(robot)
        Thread.handle_interrupt(Stopped => :never) do
          enter(robot)
          Thread.handle_interrupt(Stopped => :immediate) { yield }
        ensure
          leave(robot)
        end
      end

      # Stops the robot that is at work, too: its request to the model is given up,
      # also when the model has not said a word yet
      def stop!
        @lock.synchronize do
          @stopped = true
          @robots.each do |robot, thread|
            robot.chat.cancel
            thread.raise(Stopped)
          end
        end
      end

      private

      def enter(robot)
        @lock.synchronize do
          raise Stopped if stopped?

          @robots[robot] = Thread.current
        end
      end

      def leave(robot) = @lock.synchronize { @robots.delete(robot) }
    end
  end
end
