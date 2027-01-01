# frozen_string_literal: true

require_relative "test_helper"

# A plan that the planner wrote as text. The first four are replies of the model as they were.
class CrewWrittenPlanTest < Minitest::Test
  WrittenPlan = Htmseek::Crew::WrittenPlan
  QUESTION    = "Who works on congenital heart defects and which genes are involved?"

  def test_a_list_in_markdown_with_a_remark_after_it
    plan = WrittenPlan.read(<<~TEXT)
      Plan:

      - **Question:** #{QUESTION}
      - **Searches:**
        - "congenital heart disease genetics"
        - "congenital heart defects genetic variants"
      - **Names:** congenital heart disease, congenital heart defects
      - **Chart:** false

      The question is ambiguous in two ways, and I'll flag both in the final answer: "who works on" could mean research groups.
    TEXT

    assert_equal({ question: QUESTION, searches: [ "congenital heart disease genetics", "congenital heart defects genetic variants" ],
                   names: [ "congenital heart disease", "congenital heart defects" ], chart: false }, plan)
  end

  def test_numbered_lists_and_a_line_that_is_none_of_the_plans
    plan = WrittenPlan.read(<<~TEXT)
      - **Searches:**
        1. "congenital heart disease gene variants"

      - **Names:**
        1. "congenital heart disease"
        2. "Trisomy 18"

      - **chart:** false

      - **Approach:** Search the memory for "other things"
    TEXT

    assert_equal [ [ "congenital heart disease gene variants" ], [ "congenital heart disease", "Trisomy 18" ], false ], plan.values_at(:searches, :names, :chart)
  end

  def test_labels_without_markdown_and_a_reason_behind_the_chart
    plan = WrittenPlan.read("Plan:\n\nI'll search from several angles.\n\nSearches:\n- \"congenital heart defects GWAS\"\n\nNames:\n- \"Trisomy 18\"\n\nChart: false (the question does not ask how many)")

    assert_equal({ question: "", searches: [ "congenital heart defects GWAS" ], names: [ "Trisomy 18" ], chart: false }, plan)
  end

  def test_what_the_tool_takes_written_as_json
    plan = WrittenPlan.read("{\n  \"question\": \"What?\",\n  \"searches\": [\"drug trials\", \"drugs\"],\n  \"names\": [],\n  \"chart\": true\n}")

    assert_equal [ [ "drug trials", "drugs" ], [], true ], plan.values_at(:searches, :names, :chart)
  end

  def test_what_is_no_plan
    [ nil, "", "Done.", "The plan has been submitted to the crew.", "Searches: drugs, genes", "Chart: true", "Searches:\n\nChart: false",
      "Searches: I will look for everything there is about this and then tell you what the best of it is\nChart: false" ].each { assert_nil WrittenPlan.read(it), it.inspect }
  end

  def test_no_names_are_none
    assert_empty WrittenPlan.read("Searches: drugs\nNames: none\nChart: no")[:names]
  end
end
