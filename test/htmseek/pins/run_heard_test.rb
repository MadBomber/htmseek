# frozen_string_literal: true

require_relative "pins_helper"
require_relative "../crew_fakes"
require "minitest/mock"

# Htmseek::Crew::Run#heard: what robot_lab's hooks report, in the page's words
class RunHeardPinTest < Minitest::Test
  Event = Data.define(:role, :content, :tool_name)

  def heard(role, content = nil, tool: nil)
    run = Htmseek::Crew::Run.new("Why?", reach: Htmseek::Crew::Reach.whole(HtmseekTestRows.dataset), library: nil, model: nil)
    [].tap do |events|
      run.stub(:emit, ->(name, payload = {}) { events << [ name, payload ] }) { run.heard(:librarian, Event.new(role:, content:, tool_name: tool)) }
    end
  end

  def says(tool, **args) = heard(:tool_call, { args: args.transform_keys(&:to_s) }, tool:).dig(0, 1, :says)

  def test_a_delta_is_passed_on
    assert_equal [ [ :delta, { robot: :librarian, text: "Hello" } ] ], heard(:delta, "Hello")
  end

  def test_a_tool_call
    assert_equal [ [ :tool, { robot: :librarian, tool: "plan", says: "Makes a plan" } ] ], heard(:tool_call, { args: nil }, tool: "plan")
  end

  def test_every_tool_in_plain_words
    assert_equal "Searches for “knees”", says("search_memory", query: "knees")
    assert_equal "Looks through the answers you kept", says("kept_answers")
    assert_equal "Chooses what the writer reads", says("shelve")
    assert_equal "Looks no further", says("enough")
    assert_equal "Looks up GATA1", says("look_up", name: "GATA1")
    assert_equal "Lists drugs and chemicals in articles about leukemia", says("list_entities", type: "chemical", about: "leukemia")
    assert_equal "Lists people in articles about leukemia", says("list_entities", type: "people", about: "leukemia")
    assert_equal "Counts articles by year for knees", says("draw_chart", shows: "articles_by_year", about: "knees")
    assert_equal "Counts journals", says("draw_chart", shows: "journals", about: " ")
    assert_equal "Checks “It helps”", says("verdict", claim: "It helps")
    assert_equal "unheard_of", says("unheard_of")
  end

  def result(content) = heard(:tool_result, content, tool: "search_memory").dig(0, 1)

  def test_a_result_is_its_first_line
    assert_equal({ robot: :librarian, tool: "search_memory", ok: true, says: "Found 2." }, result({ result: " Found 2. \nmore" }))
    assert_equal "", result({ result: nil })[:says]
  end

  def test_a_halt_is_read_for_its_content
    assert_equal "Done.", result({ result: RubyLLM::Tool::Halt.new("Done.\nx") })[:says]
  end

  def test_an_error_is_told_in_place_of_the_result
    assert_equal({ robot: :librarian, tool: "search_memory", ok: false, says: "no database" }, result({ error: "no database", result: "x" }))
  end

  def test_other_roles_are_not_told
    assert_empty heard(:thinking, "hm")
  end
end
