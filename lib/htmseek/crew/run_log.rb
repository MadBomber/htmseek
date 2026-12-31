# frozen_string_literal: true

require "fileutils"
require "robot_lab"
require "robot_lab/audit"

module Htmseek
  module Crew
    # robot_lab-audit's log of every run, robot and tool call, in storage/htmseek/audit.db
    module RunLog
      PATH = File.join(STORAGE, "audit.db")
      FAR  = 2000 # runs, of all collections, that are looked at for those of one
      WAIT = 5000 # milliseconds that a run waits for another process to finish writing

      # The log as robot_lab-audit opens it refuses a second writer at once ("database is locked"), and
      # the crew's run ends with that. Every process that answers questions writes to the one file: the
      # server's, when it has several, and whatever else asks a crew. So a writer waits for the other,
      # and other threads work on meanwhile.
      class Waiting < RobotLab::Audit::EventLog
        # @param wait [Integer] milliseconds
        def initialize(db_path:, wait: WAIT)
          super(db_path:)
          @db.busy_handler_timeout = wait
        end
      end

      # The log knows a run by a value of the current thread. The librarians
      # work in threads of their own, so each task is told.
      class Thread < RobotLab::Hook
        self.namespace = :htmseek_run

        class << self
          def before_network_run(context) = context.memory.set(:run_id, ::Thread.current[:robot_lab_audit_run_id])

          def around_task(context)
            ::Thread.current[:robot_lab_audit_run_id] = context.memory.get(:run_id)
            yield
          end
        end
      end

      @guard = Mutex.new

      module_function

      # Only this network's robots are logged, not those of the rest of HTMseek
      #
      # @param network [RobotLab::Network]
      def listen(network)
        network.on(RobotLab::Web::StreamHook)
        return if ENV["HTMSEEK_ENV"] == "test" && RobotLab::Audit::Hook.event_log.nil? # a test that wants a log sets one

        log
        network.on(RobotLab::Audit::Hook)
        network.on(Thread)
      end

      # @return [RobotLab::Audit::EventLog]
      def log = @guard.synchronize { RobotLab::Audit::Hook.event_log ||= open(PATH) }

      # @param path [String] of the file, which is made with its folder when it is not there
      # @return [Waiting]
      def open(path, wait: WAIT) = Waiting.new(db_path: path, wait:)

      # @param crew [String] see Brief: only its runs
      # @param log [RobotLab::Audit::EventLog]
      # @param pages [Array<Hash>] see Pages#list; they know the tokens, and what became of the run
      # @return [Array<Hash>] run_id:, page: id or nil, question:, state:, error:, started_at:, ms:,
      #   robots: [{ name:, ms:, tokens_in:, tokens_out:, error: }], tools: [{ robot:, name:, arguments:, result:, ms:, error: }]; the newest first
      def runs(crew, limit: 50, log: self.log, pages: [])
        by_run = pages.to_h { [ it[:run_id], it ] }
        log.network_runs(limit: FAR).select { it[:network_name] == crew }.first(limit).map do |run|
          id = run[:run_id]
          entry(run, by_run[id], log.events_for(id))
        end
      end

      # @param run [Hash] a row of the log
      # @param page [Hash, nil] what became of it
      # @param events [Array<Hash>] of its robots and tools
      # @return [Hash] see .runs
      def entry(run, page, events)
        robots, tools = events.partition { it[:event_type] == "robot_run" }
        { run_id: run[:run_id], page: page&.dig(:id), question: parse(run[:input]), state: page&.dig(:state), error: run[:error_message],
          started_at: run[:started_at], ms: run[:duration_ms]&.round, robots: robots.map { robot(it, page) }, tools: tools.map { tool(it) } }
      end

      def robot(event, page)
        name  = event[:robot_name]
        spent = page&.dig(:crew).to_a.find { it[:robot].to_s == name } || {}
        { name:, ms: event[:duration_ms]&.round, tokens_in: spent[:tokens_in], tokens_out: spent[:tokens_out], error: event[:error_message] }
      end

      def tool(event)
        { robot: event[:robot_name], name: event[:tool_name], arguments: parse(event[:input]), result: Text.shorten(result(event[:output]).lines.first.to_s.strip, 200),
          ms: event[:duration_ms]&.round, error: event[:error_message] }
      end

      # @return [String] what a tool said. A result that ended the turn is logged as the object it came in.
      def result(output)
        said   = parse(output).to_s
        halted = said[/\A#<data RubyLLM::Tool::Halt content=(".*")>\z/m, 1]
        (halted && parse(halted.gsub('\#', "#"))) || said
      end

      # @return [Object] what the log wrote as JSON; what is not JSON as it is
      def parse(text)
        text && JSON.parse(text)
      rescue JSON::ParserError
        text
      end
    end
  end
end
