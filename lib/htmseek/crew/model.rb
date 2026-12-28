# frozen_string_literal: true

require "net/http"
require "robot_lab"

module Htmseek
  module Crew
    # Makes the robots, all on one model
    class Model
      NAME     = ENV["HTMSEEK_MODEL"] || "qwen4-35b-a3b-mlx"
      PROVIDER = (ENV["HTMSEEK_PROVIDER"] || "lms").to_sym

      # Qwen thinks before it speaks, 500 to 2,000 tokens of it, and LM Studio
      # has no switch that this model obeys. An empty thought put in its mouth
      # does it: a tool call then takes three seconds and not eight.
      SILENCE = { role: "assistant", content: "<think>\n\n</think>\n\n" }.freeze

      # Of a robot that is asked for no others: rounds of tool calls, and what it may say in all
      Limits = Data.define(:rounds, :max_tokens, :temperature) do
        def initialize(rounds: 4, max_tokens: 700, temperature: 0.2) = super
      end

      # Nobody answers, or something else than a model does
      class Unreachable < StandardError; end

      # @param uri [URI::HTTP]
      # @return [String] what a server on this machine or beside it says, if it says it soon
      def self.get(uri)
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 2, read_timeout: 5) { it.get(uri.path) }.body
      end

      attr_reader :name

      def initialize(name: NAME, provider: PROVIDER)
        @name     = name
        @provider = provider
        # How many robots may ask the model at once
        @turns    = Thread::SizedQueue.new((ENV["HTMSEEK_PARALLEL"] || 1).to_i.clamp(1, 4))
      end

      # @param name [String] who it is; the run log and the page call it that
      # @param prompt [String] its instructions
      # @param tools [Array<RobotLab::Tool>]
      # @param limits [Hash] see Limits
      # @param thinks [Boolean] whether it may think first: slower, and it notices more
      # @return [RobotLab::Robot]
      def robot(name:, prompt:, tools: [], thinks: false, **limits)
        HTM.config.configure_ruby_llm(@provider)
        RubyLLM.logger.level = Logger::WARN # else it prints every request
        limits = Limits.new(**limits)
        robot = RobotLab.build(name:, system_prompt: prompt, provider: @provider, model: @name, local_tools: tools,
                               max_tool_rounds: limits.rounds, max_tokens: limits.max_tokens, temperature: limits.temperature)
        robot.chat.before_request do |payload|
          payload[:messages] << SILENCE if @name.match?(/qwen/i) && !thinks
          # A robot with tools has nothing to say otherwise
          payload[:tool_choice] = "required" if tools.any?
        end
        robot
      end

      # Waits until the model is free for one more robot
      def turn
        @turns.push(true)
        begin
          yield
        ensure
          @turns.pop
        end
      end

      # @param setting [String] where another model is named, for the advice
      # @return [void]
      # @raise [Unreachable] with what to do about it
      def check!(setting: "HTMSEEK_MODEL")
        return unless @provider == :lms

        raise Unreachable, "LM Studio does not have the model #{@name}. Download it there, or name another one in #{setting}." unless loaded.include?(@name)
      rescue SystemCallError, Timeout::Error, SocketError, JSON::ParserError
        raise Unreachable, "LM Studio does not answer at #{HTM.config.lms_url}. Start it (lms server start), load #{@name}, then try again."
      end

      private

      # @return [Array<String>] the models that LM Studio has
      def loaded
        answer = self.class.get(URI("#{HTM.config.lms_url.delete_suffix('/').delete_suffix('/v1')}/v1/models"))
        JSON.parse(answer)["data"].to_a.map { it["id"] }
      end
    end
  end
end
