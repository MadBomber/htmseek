# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Clusters.settle and .build
class ClustersPinTest < Minitest::Test
  # Two triangles with one weak tie between them
  EDGES = [ [ 0, 1, 1.0 ], [ 1, 2, 1.0 ], [ 0, 2, 1.0 ], [ 3, 4, 1.0 ], [ 4, 5, 1.0 ], [ 3, 5, 1.0 ], [ 2, 3, 0.1 ] ].freeze

  def settle(size, edges, resolution = 1.0) = Htmseek::Clusters.settle(size, edges, resolution)

  def test_each_member_ends_with_the_label_of_a_member_of_its_group
    assert_equal [ 1, 1, 1, 5, 5, 5 ], settle(6, EDGES)
  end

  # One member moves at a time: joining whole groups is left to .communities
  def test_a_high_resolution_leaves_all_alone_and_a_low_one_does_not_join_the_two_triangles
    assert_equal [ 0, 1, 2, 3, 4, 5 ], settle(6, EDGES, 100.0)
    assert_equal 2, settle(6, EDGES, 0.01).uniq.size
  end

  def test_without_ties_each_is_its_own_group
    assert_equal [ 0, 1, 2 ], settle(3, [])
    assert_equal [ 0, 1 ], settle(2, [ [ 0, 0, 0.0 ] ])
    assert_equal [], settle(0, [])
  end

  def test_a_tie_to_itself_weighs_but_moves_nobody
    assert_equal [ 0, 1 ], settle(2, [ [ 0, 0, 5.0 ], [ 1, 1, 5.0 ] ])
    assert_equal [ 1, 1 ], settle(2, [ [ 0, 1, 1.0 ] ])
  end

  def test_the_edges_are_left_alone
    edges = EDGES.map(&:dup)
    settle(6, edges)

    assert_equal EDGES, edges
  end

  # Articles 1-2 share "knee", 3-5 "eye": the larger cluster comes first.
  def graph
    points = %w[article article article article article].map { { kind: it, label: "An article" } } +
             [ { kind: "entity", label: "knee" }, { kind: "entity", label: "eye" }, { kind: "proposition", label: "A fact" },
              { kind: "tag", label: "body:unused" }, { kind: "robot", label: "Reader" } ]
    { points:, weights: [], layers: { derived: [ 7, 3 ], mentions: [ 0, 5, 1, 5, 2, 6, 3, 6, 4, 6 ], tagged: [], similar: [] } }
  end

  def test_build_puts_the_largest_first_and_every_point_somewhere_or_nowhere
    assert_equal({ clusters: [ { name: "eye", articles: 3 }, { name: "knee", articles: 2 } ], membership: [ 1, 1, 0, 0, 0, 1, 0, 0, -1, -1 ] },
                 Htmseek::Clusters.build(graph, resolution: 1.0))
  end

  # At the default resolution the three articles of "eye" are each on their own,
  # and are named after their titles
  def test_build_at_the_default_resolution
    assert_equal({ clusters: [ { name: "knee", articles: 2 } ] + ([ { name: "An article", articles: 1 } ] * 3), membership: [ 0, 0, 1, 2, 3, 0, -1, 2, -1, -1 ] },
                 Htmseek::Clusters.build(graph))
  end

  def test_build_takes_how_many_ties_are_kept_and_the_resolution
    assert_equal 5, Htmseek::Clusters.build(graph, resolution: 100.0)[:clusters].size
    assert_equal 5, Htmseek::Clusters.build(graph, keep: 0)[:clusters].size
  end
end
