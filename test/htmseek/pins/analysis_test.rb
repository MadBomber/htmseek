# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Knowledge::Analysis.accumulate: one pass of Brandes from one node
class AnalysisPinTest < Minitest::Test
  Analysis = Htmseek::Knowledge::Analysis

  def passed(source, adjacency, score = adjacency.keys.to_h { [ it, 0.0 ] })
    Analysis.accumulate(source, adjacency, score)
    score
  end

  def test_along_a_path_each_node_carries_all_that_is_behind_it
    path = { 1 => [ 2 ], 2 => [ 1, 3 ], 3 => [ 2, 4 ], 4 => [ 3 ] }

    assert_equal({ 1 => 0.0, 2 => 2.0, 3 => 1.0, 4 => 0.0 }, passed(1, path))
    assert_equal({ 1 => 0.0, 2 => 0.0, 3 => 1.0, 4 => 0.0 }, passed(2, path))
  end

  def test_two_ways_of_equal_length_share_the_credit
    diamond = { 1 => [ 2, 3 ], 2 => [ 1, 4 ], 3 => [ 1, 4 ], 4 => [ 2, 3 ] }

    assert_equal({ 1 => 0.0, 2 => 0.5, 3 => 0.5, 4 => 0.0 }, passed(1, diamond))
  end

  def test_it_adds_to_the_score_that_is_there
    assert_equal({ 1 => 7.0, 2 => 6.0, 3 => 0.0 }, passed(1, { 1 => [ 2 ], 2 => [ 1, 3 ], 3 => [ 2 ] }, { 1 => 7.0, 2 => 5.0, 3 => 0.0 }))
  end

  def test_what_cannot_be_reached_gets_nothing
    assert_equal({ 1 => 0.0, 2 => 0.0, 3 => 0.0 }, passed(1, { 1 => [], 2 => [ 3 ], 3 => [ 2 ] }))
  end
end
