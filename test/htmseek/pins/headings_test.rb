# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Observatory::Headings.tree and .place
class HeadingsPinTest < Minitest::Test
  Headings = Htmseek::Observatory::Headings

  def tag(id, name) = Htmseek::Dataset::Tag.new(id:, name:, vocabulary: "mesh", article_ids: [])

  def node(id, up, name, depth, tag, articles, children, from, to) = { id:, up:, name:, depth:, tag:, articles:, children:, from:, to: }

  def test_the_whole_tree_in_the_order_drawn
    headings = { tag(1, "diseases:blood-disease") => [ 1, 2 ], tag(2, "diseases:eye") => [ 3 ], tag(3, "anatomy") => [ 1 ] }

    assert_equal [
      node("all", nil, "All headings", 0, nil, [ 1, 2, 3 ], 2, 0.0, 1.0),
      node("diseases", "all", "Diseases", 1, nil, [ 1, 2, 3 ], 2, 0.0, 0.75),
      node("diseases:blood-disease", "diseases", "Blood disease", 2, 1, [ 1, 2 ], 0, 0.0, 0.5),
      node("diseases:eye", "diseases", "Eye", 2, 2, [ 3 ], 0, 0.5, 0.75),
      node("anatomy", "all", "Anatomy", 1, 3, [ 1 ], 0, 0.75, 1.0)
    ], Headings.tree(headings)
  end

  def test_beside_each_other_the_larger_first_then_by_name_and_places_are_rounded
    found = Headings.tree({ tag(1, "c") => [ 1 ], tag(2, "a") => [ 2 ], tag(3, "b") => [ 3 ] })

    assert_equal [ [ "a", 0.0, 0.333333 ], [ "b", 0.333333, 0.666667 ], [ "c", 0.666667, 1.0 ] ], found.drop(1).map { it.values_at(:id, :from, :to) }
  end

  def test_no_headings_leave_the_root_alone
    assert_equal [ node("all", nil, "All headings", 0, nil, [], 0, 0.0, 1.0) ], Headings.tree({})
  end

  def test_place_shares_out_the_space_it_is_given
    nodes = { [ "x" ] => { articles: [ 1 ], tag: nil }, %w[x y] => { articles: [ 1 ], tag: 5 } }

    assert_equal [ node("x", "all", "X", 1, nil, [ 1 ], 1, 0.2, 0.6), node("x:y", "x", "Y", 2, 5, [ 1 ], 0, 0.2, 0.6) ],
                 Headings.place([ "x" ], nodes, { [ "x" ] => [ %w[x y] ] }, 0.2, 0.6)
  end
end
