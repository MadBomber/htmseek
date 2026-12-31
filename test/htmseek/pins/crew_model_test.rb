# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Htmseek::Crew::Model without a model
class CrewModelPinTest < Minitest::Test
  include WebMock::API

  Model = Htmseek::Crew::Model

  def teardown = WebMock.reset!

  def url = "#{HTM.config.lms_url.delete_suffix('/').delete_suffix('/v1')}/v1/models"

  def refusal(**answer)
    stub_request(:get, url).to_return(**answer)
    assert_raises(Model::Unreachable) { Model.new(name: "m", provider: :lms).check! }.message
  end

  def test_check_passes_when_lm_studio_has_the_model
    stub_request(:get, url).to_return(body: '{"data":[{"id":"m"}]}')

    assert_nil Model.new(name: "m", provider: :lms).check!
  end

  def test_check_says_that_the_model_is_missing_and_where_to_name_another
    message = "LM Studio does not have the model m. Download it there, or name another one in HTMSEEK_MODEL."

    assert_equal message, refusal(body: '{"data":[{"id":"other"}]}')
    assert_equal message, refusal(body: "{}")
  end

  def test_check_says_that_lm_studio_does_not_answer
    assert_match(/\ALM Studio does not answer at /, refusal(body: "not json"))
    stub_request(:get, url).to_raise(Errno::ECONNREFUSED)
    assert_raises(Model::Unreachable) { Model.new(name: "m", provider: :lms).check! }
  end

  def test_another_provider_is_not_asked
    assert_nil Model.new(name: "m", provider: :openai).check!
  end

  def test_a_turn_gives_the_blocks_value_and_is_given_back_after_a_failure
    model = Model.new(name: "m", provider: :lms)

    assert_raises(RuntimeError) { model.turn { raise "x" } }
    assert_equal 2, model.turn { 2 }
  end

  # What a request of the robot gets before it is sent
  def payload(name, tools: [], thinks: false)
    hook  = nil
    chat  = Object.new
    chat.define_singleton_method(:before_request) { |&block| hook = block }
    built = Data.define(:chat).new(chat)
    RobotLab.stub(:build, built) do
      assert_same built, Model.new(name:, provider: :lms).robot(name: "r", prompt: "p", tools:, thinks:)
    end
    { messages: [] }.tap { hook.call(it) }
  end

  def test_qwen_is_given_an_empty_thought_unless_it_may_think
    assert_equal [ Model::SILENCE ], payload("Qwen-x")[:messages]
    assert_empty payload("qwen-x", thinks: true)[:messages]
    assert_empty payload("llama")[:messages]
  end

  def test_a_robot_with_tools_must_call_one
    assert_equal "required", payload("llama", tools: [ :one ])[:tool_choice]
    refute payload("llama").key?(:tool_choice)
  end
end
