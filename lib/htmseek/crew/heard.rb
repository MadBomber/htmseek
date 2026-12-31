# frozen_string_literal: true

require "robot_lab"

module Htmseek
  module Crew
    # What robot_lab's hooks report of a robot, as an event for the page
    class Heard
      # What each tool call is called in plain words
      CALLS = {
        "plan" => ->(_) { "Makes a plan" },
        "search_memory" => ->(given) { "Searches for “#{given[:query]}”" },
        "kept_answers" => ->(_) { "Looks through the answers you kept" },
        "shelve" => ->(_) { "Chooses what the writer reads" },
        "enough" => ->(_) { "Looks no further" },
        "look_up" => ->(given) { "Looks up #{given[:name]}" },
        "list_entities" => ->(given) { "Lists #{given[:asked]} in articles about #{given[:about]}" },
        "draw_chart" => ->(given) { "Counts #{given[:shows].to_s.tr('_', ' ')}#{" for #{given[:about]}" unless given[:about].to_s.strip.empty?}" },
        "verdict" => ->(given) { "Checks “#{given[:claim]}”" }
      }.freeze

      # @param robot [Symbol]
      # @param event [RobotLab::Web::Event]
      # @param types [Hash{String => String}] what each type of entity is called, see Words#types
      def initialize(robot, event, types = {})
        @types   = types
        @robot   = robot
        @role    = event.role
        @tool    = event.tool_name
        @content = event.content
      end

      # @return [Array(Symbol, Hash), nil] name and payload; nil for what the page is not told
      def event
        case @role
        when :delta       then [ :delta, { robot: @robot, text: @content } ]
        when :tool_call   then [ :tool, { robot: @robot, tool: @tool, says: call } ]
        when :tool_result then [ :tool_result, { robot: @robot, tool: @tool, ok: error.nil?, says: result.to_s.lines.first.to_s.strip } ]
        end
      end

      private

      def call = CALLS.fetch(@tool, ->(_) { @tool }).call(given)

      # @return [Hash] what the tool was given, and what the type it was asked for is called
      def given
        arguments = @content[:args].to_h.transform_keys(&:to_sym)
        type      = arguments[:type]
        { **arguments, asked: @types.fetch(type.to_s, type) }
      end

      def error = @content[:error]

      # @return [Object] the error in place of the result, and what a halt says in place of the halt
      def result
        given = error || @content[:result]
        given.is_a?(RubyLLM::Tool::Halt) ? given.content : given
      end
    end
  end
end
