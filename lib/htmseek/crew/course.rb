# frozen_string_literal: true

require_relative "members"
require_relative "skeptic"
require_relative "run_log"

module Htmseek
  module Crew
    # The way of a question through the crew, from the first robot to how it ended
    class Course
      # The order they are drawn in
      MEMBERS = { planner: Planner, librarian: Librarian, cataloguer: Cataloguer, analyst: Analyst, writer: Writer, skeptic: Skeptic }.freeze
      # Whom each waits for. The librarian, the cataloguer and the analyst start together.
      AFTER   = { planner: :none, librarian: %i[planner], cataloguer: %i[planner], analyst: %i[planner],
                  writer: %i[librarian cataloguer analyst], skeptic: %i[writer] }.freeze

      # @param run [Run]
      # @param desk [Desk] of the run
      # @param model [Model]
      def initialize(run, desk, model)
        @run   = run
        @desk  = desk
        @model = model
      end

      # For error messages: not all that it holds
      def inspect = "#<#{self.class}>"

      # Whatever goes wrong, the desk says how it ended
      def go
        @model.check!
        @desk.network = assemble
        @desk.network.run(@run.question)
        conclude
      rescue Model::Unreachable => e
        offline(e.message)
      rescue StandardError => e
        HTM.logger.error "HTMseek crew: #{e.class}: #{e.message}\n#{e.backtrace.first(8).join("\n")}"
        offline("The crew came to a halt: #{e.message}")
      end

      private

      def assemble
        # In threads, not fibers: a database connection belongs to a thread
        name    = @run.crew
        network = RobotLab::Network.new(name:, concurrency: :threads, memory: RobotLab::Memory.new(network_name: name, backend: :hash))
        MEMBERS.each { |member, kind| network.task(member, kind.new(member, @run, @model), depends_on: AFTER.fetch(member)) }
        RunLog.listen(network)
        network
      end

      def conclude
        return @desk.finish("stopped", "You stopped the crew. This is what it had by then.") if @run.stopped?

        trouble = @run.trouble
        answer  = @desk.answer
        return offline(explain(trouble)) if trouble && answer.nil?

        @run.emit(:answer, @desk.answer_card.merge(final: true))
        @desk.finish(answer.unknown? || answer.empty? ? "unknown" : "answered", (unchecked(trouble) if trouble))
      end

      # Without the model there is no answer, but a word search still finds things
      def offline(message)
        search_words if @desk.pool.empty?
        @desk.finish("offline", message)
      end

      def search_words
        @run.collect(@run.library.search_words(@run.question))
      rescue StandardError => e
        HTM.logger.error "HTMseek crew: #{e.class}: #{e.message}"
      end

      def unchecked(error) = "The skeptic could not finish. What it did not check is marked. #{explain(error)}"

      # @param error [StandardError]
      # @return [String] for the page
      def explain(error)
        reason = error.message
        case error
        when RubyLLM::ContextLengthExceededError then "The question needs more text than the model can read at once. Load the model with a longer context, or ask something narrower."
        when RubyLLM::Error, Faraday::Error, SystemCallError then "The model stopped answering: #{reason}"
        else "The crew came to a halt: #{reason}"
        end
      end
    end
  end
end
