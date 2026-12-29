# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# The crew's tools, each with a run that only takes note
class CrewToolsPinTest < Minitest::Test
  include PinWorld

  Tools = Htmseek::Crew::Tools

  class Run
    attr_reader :collected, :plan, :data, :library, :asked, :charts

    def words = Htmseek::Crew::Words.new(Htmseek::Ward::DOMAIN)

    def initialize(data: nil, library: nil, plan: { chart: false })
      @data, @library, @plan, @asked = data, library, plan, "Which drugs help in leukemia?"
      @collected = []
      @charts = []
    end

    def reach = Htmseek::Crew::Reach.whole(data)
    def collect(found, weight: 1.0) = (@collected << [ found, weight ]) && found
    def draw = yield(@charts.size + 1)&.tap { @charts << it }
    def earlier!(found) = @collected << [ :earlier, found ]
  end

  # What a tool says: the content of the halt it throws, or the text it gives back
  def said(tool, **arguments)
    result = catch(:ruby_llm_tool_halt) { tool.execute(**arguments) }
    result.respond_to?(:content) ? result.content : result
  end

  def data
    @data ||= PinWorld.dataset(articles: [ 1 ], entities: [ entity(1, "cytarabine", "chemical") ], mentions: { 1 => [ 1 ] })
  end

  def library(**answers)
    Object.new.tap { |one| answers.each { |name, answer| one.define_singleton_method(name) { |*, **| answer } } }
  end

  def test_names_are_without_their_modules
    assert_equal %w[look_up list_entities draw_chart enough verdict], [ Tools::LookUp, Tools::ListEntities, Tools::DrawChart, Tools::Enough, Tools::Verdict ].map { it.new(nil).name }
  end

  def test_enough_says_why_or_a_stock_sentence
    assert_equal "All there", said(Tools::Enough.new(Run.new), reason: " All there ")
    assert_equal "Nothing more is needed.", said(Tools::Enough.new(Run.new), reason: " ")
  end

  def test_look_up
    found = { entity: Data.define(:name).new("GATA1"), articles: 2, related: %w[a b c d e], evidence: %i[x] }
    run   = Run.new(library: library(entity: found))

    assert_equal "GATA1: in 2 articles, most often with a, b, c, d.", said(Tools::LookUp.new(run), name: "GATA1")
    assert_equal [ [ %i[x], 0.6 ] ], run.collected
    assert_equal "The memory knows nothing by the name zz.", said(Tools::LookUp.new(Run.new(library: library(entity: nil))), name: "zz")
  end

  def test_list_entities
    one  = { entity: Data.define(:name).new("cytarabine"), evidence: nil }
    run  = Run.new(data:, library: library(entities: [ one ] * 7))
    text = said(Tools::ListEntities.new(run), about: "leukemia", type: "chemical")

    assert_equal "Found 7 drugs and chemicals in articles about leukemia: cytarabine, cytarabine, cytarabine, cytarabine, cytarabine and 2 more.", text
    assert_equal [ [ [], 0.8 ] ], run.collected
  end

  def test_list_entities_draws_no_chart_when_the_plan_has_one_of_the_analyst
    run = Run.new(data:, library: library(entities: [ { entity: Data.define(:name).new("x"), evidence: :e } ]), plan: { chart: true })
    said(Tools::ListEntities.new(run), about: "leukemia", type: "chemical")

    assert_empty run.charts
    assert_equal [ [ [ :e ], 0.8 ] ], run.collected
  end

  def test_list_entities_that_has_nothing_to_list
    assert_equal "There is no type person.", said(Tools::ListEntities.new(Run.new), about: "x", type: "person")
    assert_equal "No genes and proteins in articles about leukemia.",
                 said(Tools::ListEntities.new(Run.new(library: library(entities: []))), about: "leukemia", type: "gene")
  end

  def test_draw_chart
    run = Run.new(data:)

    assert_equal "Drew “Drugs and chemicals in articles in the memory”, 1 article.", said(Tools::DrawChart.new(run), shows: "entities", type: "chemical")
    assert_equal "There is nothing to count about zebra.", said(Tools::DrawChart.new(Run.new(data:)), shows: "rooms", about: "zebra")
    assert_match(/\AThere is no chart "pie"/, said(Tools::DrawChart.new(run), shows: "pie"))
  end

  def test_kept_answers
    earlier = Data.define(:question, :memory_ids)
    lib     = Object.new
    lib.define_singleton_method(:kept) { |_| [ earlier.new("A?", [ 1, 2 ]), earlier.new("B?", [ 2 ]) ] }
    lib.define_singleton_method(:memories) { it }
    run = Run.new(library: lib)

    assert_equal "Found 2 kept answers: A? / B?", said(Tools::KeptAnswers.new(run), query: "q")
    assert_equal [ [ 1, 2 ], 0.3 ], run.collected.last
    assert_equal "No answer that was kept is about this.", said(Tools::KeptAnswers.new(Run.new(library: library(kept: [], memories: []))), query: "q")
  end

  def test_search_memory_reports_what_it_found
    run = Run.new(library: library(search: []))

    assert_equal "Found nothing that has to do with it.", said(Tools::SearchMemory.new(run), query: "q")
  end

  def test_a_verdict
    assert_equal "Its sources say this", said(Tools::Verdict.new(nil), claim: "c", verdict: "supported")
    assert_equal "Struck out: no", said(Tools::Verdict.new(nil), claim: "c", verdict: "unsupported", problem: "no")
  end
end
