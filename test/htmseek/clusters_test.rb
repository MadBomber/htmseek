# frozen_string_literal: true

require_relative "test_helper"

# Grouping the articles of a graph by topic, without a database
class HtmseekClustersTest < Minitest::Test
  # Articles 0-2 have the tag knee, 3-5 the tag eye, and all of them the
  # entity trial. Proposition 6 is from article 0.
  def graph(similar: [], weights: [])
    points = Array.new(6) { { kind: "article", label: "Article #{it}" } } +
             [ { kind: "proposition", label: "A fact" }, { kind: "tag", label: "body:knee-pain" }, { kind: "tag", label: "body:eye" },
              { kind: "entity", label: "trial" }, { kind: "robot", label: "Reader" } ]
    mentions = (0..5).flat_map { [ it, 9 ] }
    { points:, weights:, layers: { derived: [ 6, 0 ], tagged: [ 6, 7, 1, 7, 2, 7, 3, 8, 4, 8, 5, 8 ], mentions:, similar: } }
  end

  def test_articles_with_the_same_tags_are_a_cluster_named_after_them
    built = Htmseek::Clusters.build(graph)

    assert_equal [ { name: "knee pain", articles: 3 }, { name: "eye", articles: 3 } ], built[:clusters]
    assert_equal [ 0, 0, 0, 1, 1, 1 ], built[:membership].first(6)
  end

  def test_other_points_go_with_their_articles_unless_shared_by_the_clusters
    assert_equal [ 0, 0, 1, -1, -1 ], Htmseek::Clusters.build(graph)[:membership].last(5)
  end

  def test_no_articles_give_no_clusters
    empty = { points: [], weights: [], layers: { derived: [], tagged: [], mentions: [], similar: [] } }

    assert_equal({ clusters: [], membership: [] }, Htmseek::Clusters.build(empty))
  end

  def test_an_article_like_no_other_is_a_cluster_named_after_its_title
    lone = { points: [ { kind: "article", label: "Alone" } ], weights: [], layers: { derived: [], tagged: [], mentions: [], similar: [] } }

    assert_equal [ { name: "Alone", articles: 1 } ], Htmseek::Clusters.build(lone)[:clusters]
  end

  def test_similarity_joins_the_articles_of_the_propositions
    assert_equal({ [ 0, 1 ] => 1.0 }, Htmseek::Clusters.similarity({ 0 => 0, 6 => 0, 1 => 1 }, [ 6, 1, 6, 0, 6, 99 ], [ 0.8, 0.9, 0.9 ]))
  end

  def test_a_term_of_every_article_ties_none
    assert_empty Htmseek::Clusters.ties({ 9 => [ 0, 1 ] }, {}, 2)
  end

  def test_nearest_keeps_the_strongest_ties_of_each_article
    ties = { [ 0, 1 ] => 0.9, [ 0, 2 ] => 0.5, [ 1, 2 ] => 0.1 }

    assert_equal [ [ 0, 1 ], [ 0, 2 ] ], Htmseek::Clusters.nearest(ties, keep: 1).keys.sort
  end

  def test_two_tight_groups_with_a_weak_tie_are_two_communities
    ties = { [ 0, 1 ] => 1.0, [ 1, 2 ] => 1.0, [ 0, 2 ] => 1.0, [ 3, 4 ] => 1.0, [ 4, 5 ] => 1.0, [ 3, 5 ] => 1.0, [ 2, 3 ] => 0.1 }

    assert_equal [ [ 0, 1, 2 ], [ 3, 4, 5 ] ], Htmseek::Clusters.communities((0..5).to_a, ties, resolution: 1.0).map(&:sort).sort
  end

  def test_labels_are_numbered_in_the_order_they_come
    assert_equal [ 0, 1, 0, 2 ], Htmseek::Clusters.consecutive([ 5, 2, 5, 0 ])
    assert_empty Htmseek::Clusters.consecutive([])
  end

  def test_the_edges_of_joined_members_are_added_up
    assert_equal [ [ 0, 0, 1.0 ], [ 0, 1, 1.0 ] ], Htmseek::Clusters.joined([ [ 0, 1, 1.0 ], [ 1, 2, 0.75 ], [ 2, 0, 0.25 ] ], [ 0, 0, 1 ])
  end

  def test_a_round_joins_the_members_of_a_group
    groups, edges = Htmseek::Clusters.merged([ [ 7 ], [ 8 ], [ 9 ] ], [ [ 0, 1, 1.0 ] ], 1.0)

    assert_equal [ [ 7, 8 ], [ 9 ] ], groups
    assert_equal [ [ 0, 0, 1.0 ] ], edges
  end

  def test_products_weigh_a_rare_term_more
    dots, squares = Htmseek::Clusters.products([ [ 0, 1 ], [ 1, 0, 2 ] ], 4)
    rare, common  = [ 2.0, 4 / 3.0 ].map { Math.log(it)**2 }

    assert_in_delta rare + common, dots[[ 0, 1 ]]
    assert_in_delta common, dots[[ 1, 2 ]]
    assert_in_delta common, squares[2]
  end

  def test_scaled_divides_by_the_totals_of_both
    assert_equal({ [ 0, 1 ] => 0.5 }, Htmseek::Clusters.scaled({ [ 0, 1 ] => 3.0 }, { 0 => 4.0, 1 => 9.0 }))
  end

  def test_a_wording_tells_about_a_group_when_two_articles_have_it_and_it_is_not_common
    assert_operator Htmseek::Clusters.telling([ 0, 1, 2 ], [ 0, 1 ], 20), :>, 0
    assert_nil Htmseek::Clusters.telling([ 0, 1, 2 ], [ 0, 9 ], 20), "one article of the group"
    assert_nil Htmseek::Clusters.telling([ 0, 1 ], (0..9).to_a, 20), "half of all have it"
  end

  def test_a_point_is_in_the_cluster_of_its_article_or_of_most_of_its_articles
    points = Array.new(3) { { kind: "article" } }

    assert_equal [ 1, 0, -1 ], Htmseek::Clusters.membership(points, { 0 => 0 }, { 1 => [ 5, 6, 0 ] }, [ [ 5, 6 ], [ 0 ] ])
  end

  def test_home_needs_more_than_half_of_the_articles
    cluster = { 0 => 0, 1 => 0, 2 => 1 }

    assert_equal 0, Htmseek::Clusters.home([ 0, 1, 2 ], cluster)
    assert_equal(-1, Htmseek::Clusters.home([ 0, 2 ], cluster))
    assert_equal(-1, Htmseek::Clusters.home(nil, cluster))
  end

  def test_a_name_leaves_out_common_terms_and_repeats
    wordings = { "knee" => [ 0, 1 ], "knee pain" => [ 0, 1 ], "hip" => [ 0, 1 ], "trial" => (0..19).to_a, "eye" => [ 5, 6 ] }

    assert_equal "hip, knee", Htmseek::Clusters.name([ 0, 1, 2 ], wordings, 20)
    assert_nil Htmseek::Clusters.name([ 7, 8 ], wordings, 20)
  end

  def test_tags_that_end_alike_are_one_wording
    points = [ { label: "a:down-syndrome" }, { label: "Down syndrome" } ]

    assert_equal({ "down syndrome" => [ 4, 5 ] }, Htmseek::Clusters.wordings({ 0 => [ 4 ], 1 => [ 4, 5 ] }, points))
  end
end
