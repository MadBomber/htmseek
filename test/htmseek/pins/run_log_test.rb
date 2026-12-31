# frozen_string_literal: true

require_relative "pins_helper"

# What Htmseek::Crew::RunLog makes of its entries
class RunLogPinTest < Minitest::Test
  RunLog = Htmseek::Crew::RunLog

  def event(**) = { robot_name: "writer", tool_name: "t", input: '{"a":1}', output: nil, duration_ms: 1.6, error_message: nil, ** }

  def test_a_tool_call
    assert_equal({ robot: "writer", name: "t", arguments: { "a" => 1 }, result: "first", ms: 2, error: nil }, RunLog.tool(event(output: "first \nsecond")))
  end

  def test_a_halt_is_read_from_the_object_it_came_in
    assert_equal 'Done: "x"', RunLog.tool(event(output: '#<data RubyLLM::Tool::Halt content="Done: \"x\"">'))[:result]
  end

  def test_a_robot_has_the_tokens_of_its_page
    page = { crew: [ { robot: :writer, tokens_in: 3, tokens_out: 4 } ] }

    assert_equal({ name: "writer", ms: 2, tokens_in: 3, tokens_out: 4, error: nil }, RunLog.robot(event, page))
    assert_nil RunLog.robot(event, nil)[:tokens_in]
  end

  def test_what_is_not_json_is_given_as_it_is
    assert_equal "no", RunLog.parse("no")
    assert_nil RunLog.parse(nil)
  end
end
