# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Crew::Reading#read, through Check.read
class ReadingPinTest < Minitest::Test
  Check   = Htmseek::Crew::Check
  SOURCES = { 5 => "Forty children with DS improved in balance.", 6 => "Sleep was poor." }.freeze

  def read(*lines) = Check.read(lines.join("\n"), SOURCES)

  def test_labels_in_any_case_with_colon_or_bar_and_with_marks_before
    check = read('who | 5 | "Forty children" | yes', "**Verdict:** Supported", "Answers | no")

    assert_equal [ "supported", false ], [ check.verdict, check.answers ]
    assert_equal({ 5 => "forty children" }, check.quotes)
  end

  def test_the_first_of_a_label_counts
    assert_equal "unsupported", read("verdict: unsupported", "verdict: supported").verdict
    assert_equal "unsupported", read('who | 5 | "Forty children" | yes', "verdict: not supported").verdict
  end

  def test_a_row_needs_three_cells_and_ends_in_yes_or_no
    [ "5 | yes", 'who | 5 | "Forty children" | maybe', "Part | Source | Words | Yes/No", "Part | Source | Words | yes or no" ].each do |line|
      assert_equal "unsupported", read(line, "verdict: supported").verdict, line
    end
  end

  def test_the_question_put_among_the_parts_is_no_part
    [ "it answers the question", "claim answers what was asked" ].each do |first|
      check = read('who | 5 | "Forty children" | yes', "#{first} | 5 | no", "verdict: supported")

      assert_equal [ "supported", false ], [ check.verdict, check.answers ], first
    end
  end

  # A row that begins with "answers" is taken for the label, whose value then
  # begins with the source and not with "no"
  def test_a_row_of_cells_that_begins_with_answers_is_read_as_the_label
    assert read('who | 5 | "Forty children" | yes', "Answers | 5 | no", "verdict: supported").answers
  end

  def test_a_source_not_named_or_wrongly_named_is_found_anyway
    assert_equal({ 6 => "sleep was poor" }, read('rest | 5 | "Sleep was poor" | yes', "verdict: supported").quotes)
  end

  # The second cell is taken for the source, so a row of three has no words left
  def test_a_row_without_a_cell_for_the_source_proves_nothing
    assert_equal "unsupported", read('rest | "Sleep was poor" | yes', "verdict: supported").verdict
  end

  def test_of_the_pieces_left_out_each_must_be_there_and_the_longest_is_the_quote
    check = read('who | 5 | "Forty … improved in balance" | yes', "verdict: supported")

    assert_equal({ 5 => "improved in balance" }, check.quotes)
    assert_equal "unsupported", read('who | 5 | "Forty [adults] ... adults" | yes', "verdict: supported").verdict
  end

  def test_a_part_without_its_words_makes_it_partly_and_says_which
    check = read('who | 5 | "Forty children" | yes', 'it lasted a year. | 5 | "one year" | yes', "verdict: supported")

    assert_equal [ "partly", "Its sources do not say this: it lasted a year.", true ], [ check.verdict, check.why, check.loose ]
  end

  def test_the_problem_written_is_the_reason
    check = read('who | 5 | "Forty children" | yes', "how long | 5 | | no", "verdict: partly", "problem: **no year given**", "fixed: Forty improved.")

    assert_equal [ "partly", "no year given", "Forty improved.", false ], [ check.verdict, check.why, check.fixed, check.loose ]
  end

  def test_without_parts_or_problem_a_general_reason
    assert_equal "Its sources do not say all of this.", read("verdict: supported").why
  end

  def test_a_reader_who_saw_no_source_is_loose
    [ "no source text was found", "the text was not supplied", "No text for it given" ].each do |problem|
      assert read("verdict: unsupported", "problem: #{problem}").loose, problem
    end
  end

  def test_no_verdict_no_check
    assert_nil read('who | 5 | "Forty children" | yes')
    assert_nil read("verdict: fine")
    assert_nil Check.read(nil, SOURCES)
  end
end
