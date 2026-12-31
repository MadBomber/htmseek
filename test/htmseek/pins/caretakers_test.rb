# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Htmseek::Caretakers: the module over the teams
class CaretakersPinTest < Minitest::Test
  Caretakers = Htmseek::Caretakers

  def teardown = Caretakers.reset!

  def test_settings_are_the_teams_with_the_model_of_htmseek
    Caretakers.reset!

    assert_equal [ :lms, ENV["HTMSEEK_MODEL"] || "qwen4-35b-a3b-mlx" ], Caretakers.settings.values_at(:provider, :model)
    assert_same Caretakers.settings, Caretakers.settings
  end

  def test_the_queue_and_the_proposals_are_made_once_and_forgotten_on_reset
    here, there = %w[here there].each_with_index.map { |namespace, id| Data.define(:id, :namespace).new(id:, namespace:) }
    office = Caretakers.for(here)

    assert_same office, Caretakers.for(here)
    refute_same office.queue, Caretakers.for(there).queue
    refute_same office.proposals, Caretakers.for(there).proposals
    Caretakers.reset!
    refute_same office, Caretakers.for(here)
  end

  def test_a_page_of_cases_drops_what_is_gone_and_reads_again
    pages = [ [ [ "a", 1 ], [ "b", 2 ] ], [ [ "a", 1 ] ] ]
    dropped = []
    queue = Object.new
    queue.define_singleton_method(:page) { |*| pages.shift }
    queue.define_singleton_method(:drop) { |slug, &block| dropped << [ slug, %w[a b].select { block.call(it, nil) } ] }
    shown = Object.new
    shown.define_singleton_method(:show) { |_slug, pairs| pairs.select { it.first == "a" }.map { { key: it.first } } }
    proposals = Data.define(:open_ids).new({ "a" => 9 })

    office = Caretakers::Office.new("n", queue:, proposals:)
    found  = Caretakers::Cases.stub(:new, shown) { office.cases("tag_curator", 0, 10, nil) }

    assert_equal [ { key: "a", proposal: 9 } ], found
    assert_equal [ [ "tag_curator", [ "b" ] ] ], dropped
  end

  Chunk    = Data.define(:content, :thinking)
  Thought  = Data.define(:text)
  Call     = Data.define(:name, :arguments)
  Result   = Data.define(:content)

  # The hooks of the robot, and what they tell
  def hooks
    team  = HTM::Robots.team_classes.fetch("tag_curator").new(settings: Caretakers.settings)
    built = nil
    told  = []
    RobotLab.stub(:build, ->(**options) { built = options }) { Caretakers.robot(team) { |name, payload| told << [ name, payload ] } }
    [ built, told ]
  end

  def test_the_robot_of_a_team_has_its_rehearsing_tools_and_is_told_to_say_why
    built, = hooks

    assert_equal "htm_tag_curator", built[:name]
    assert built[:system_prompt].end_with?(Caretakers::EXPLAIN)
    assert_equal [ :lms, 4 ], built.values_at(:provider, :max_tool_rounds)
    assert(built[:local_tools].all? { it.is_a?(Caretakers::Rehearsal::Tool) })
  end

  def test_what_the_robot_says_thinks_and_calls_is_passed_on
    built, told = hooks
    built[:on_content].call(Chunk.new(content: "Hi", thinking: Thought.new("hm")))
    built[:on_content].call(Chunk.new(content: "", thinking: nil))
    built[:on_tool_call].call(Call.new("pass", { a: 1 }))

    assert_equal [ [ :thought, { text: "hm" } ], [ :text, { text: "Hi" } ], [ :tool, { name: "pass", arguments: { a: 1 } } ] ], told
  end

  def test_of_a_result_only_a_refusal_is_told
    built, told = hooks
    [ Result.new({ error: "no" }), { error: "never" }, '{:error=>"not that"}', '{"error": "nor this"}', "fine", { ok: 1 } ].each { built[:on_tool_result].call(it) }

    assert_equal [ "no", "never", "not that", "nor this" ], told.map { it.last[:error] }
    assert_equal [ :refused ], told.map(&:first).uniq
  end
end
