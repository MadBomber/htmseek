# frozen_string_literal: true

require_relative "test_helper"
require_relative "../support/sentences"

# The triple rules are the heart of the knowledge view, so they are tested on
# their own, with the sentences of test/support/sentences.rb and no database.
# Those of medicine read the same ones in test/plugins/biomedical.
class HtmseekKnowledgeTest < Minitest::Test
  include InTheCollection

  include Htmseek::Knowledge
  include Sentences::Relations

  def domain = Htmseek::Ward::DOMAIN

  # ── Cooccurrence (nPMI) ──

  def test_npmi_is_one_when_always_together
    assert_in_delta 1.0, Cooccurrence.npmi(2, 2, 2, 10), 1e-9
  end

  def test_npmi_is_zero_when_independent
    assert_in_delta 0.0, Cooccurrence.npmi(5, 2, 1, 10), 1e-9 # df_ab == df_a*df_b/N
  end

  def test_edges_drop_rare_and_self_pairs
    # 1 and 2 share two articles (better than chance); 3 shares only one with each
    sets = { 1 => [ 1, 2, 3 ], 2 => [ 1, 2, 4 ], 3 => [ 1 ] }
    edges = Cooccurrence.edges(sets, 10, min_shared: 2)
    assert_equal [ [ 1, 2 ] ], edges.map { [ it.a, it.b ] }
    assert_equal [ 1, 2 ], edges.first.articles
  end

  def test_a_hub_does_not_out_score_a_tight_pair
    # hub 1 is in every article; 2 and 3 are only ever together
    sets = { 1 => (1..10).to_a, 2 => [ 1, 2 ], 3 => [ 1, 2 ] }
    edges = Cooccurrence.edges(sets, 10, min_shared: 2)
    tight = edges.find { it.a == 2 && it.b == 3 }
    hub   = edges.find { [ it.a, it.b ].include?(1) }
    assert tight.npmi > (hub&.npmi || -1), "the tight pair should score above the hub pair"
  end

  # ── Analysis ──

  def test_communities_split_two_cliques
    adjacency = { 1 => [ 2, 3 ], 2 => [ 1, 3 ], 3 => [ 1, 2 ], 4 => [ 5, 6 ], 5 => [ 4, 6 ], 6 => [ 4, 5 ] }
    labels = Analysis.communities(adjacency)
    assert_equal labels[1], labels[2]
    assert_equal labels[2], labels[3]
    assert_equal labels[4], labels[6]
    refute_equal labels[1], labels[4]
  end

  def test_betweenness_finds_the_bridge
    # a path 1-2-3-4-5: node 3 is on the most shortest paths
    adjacency = { 1 => [ 2 ], 2 => [ 1, 3 ], 3 => [ 2, 4 ], 4 => [ 3, 5 ], 5 => [ 4 ] }
    score = Analysis.betweenness(adjacency)
    assert_equal 3, score.max_by { |_node, value| value }.first
  end

  def test_gaps_are_pairs_that_never_meet_but_share_neighbours
    # A and C never link, but share B1, B2, B3
    adjacency = {
      a: %i[b1 b2 b3], c: %i[b1 b2 b3],
      b1: %i[a c], b2: %i[a c], b3: %i[a c]
    }
    gaps = Analysis.gaps(adjacency, min_shared: 3)
    assert_equal 1, gaps.size
    assert_equal %i[a c], [ gaps.first.a, gaps.first.c ].sort
    assert_equal %i[b1 b2 b3], gaps.first.shared.sort
  end

  def test_no_gap_when_the_pair_already_meets
    adjacency = { a: %i[c b1 b2 b3], c: %i[a b1 b2 b3], b1: %i[a c], b2: %i[a c], b3: %i[a c] }
    assert_empty Analysis.gaps(adjacency, min_shared: 3)
  end

  # ── Against the real corpus (skips when the database is not reachable) ──

  # The graph built from the fixture, or nil without a database
  def self.live_graph
    return @live_graph if defined?(@live_graph)

    @live_graph = begin
      data = Htmseek::Dataset.for(Collection.first(slug: MemoryFixture::SLUG))
      Htmseek::Knowledge.for(data) if data.articles.any?
    rescue Sequel::Error
      nil
    end
  end

  def live = self.class.live_graph || skip("the test database is not there or has no articles")

  def test_the_layout_in_node
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)

    assert system("node", File.join(__dir__, "knowledge_layout_test.mjs"))
  end

  def test_no_lead_pair_shares_an_article
    graph = live
    data = Htmseek::Dataset.for(Collection.first(slug: MemoryFixture::SLUG))
    offenders = graph.leads.select do |lead|
      a = data.entity(lead[:a][:id]).article_ids.to_set
      c = data.entity(lead[:c][:id]).article_ids.to_set
      a.intersect?(c)
    end
    assert_empty offenders.map { "#{it[:a][:name]} / #{it[:c][:name]}" },
                 "a lead must join two things that never appear in the same article"
  end

  def test_each_lead_arm_rests_on_a_different_article
    graph = live
    bad = graph.leads.flat_map { |lead| lead[:via] }.reject { (it[:ab] + it[:bc]).uniq.size >= 2 }
    assert_empty bad, "A-B and B-C must be backed by more than one article between them"
  end

  def test_ego_has_neighbours_whenever_a_raw_co_mention_exists
    graph = live
    data = Htmseek::Dataset.for(Collection.first(slug: MemoryFixture::SLUG))
    sets = data.entities.to_h { [ it.id, it.article_ids.to_set ] }
    empties = data.entities.select do |entity|
      has_co = data.entities.any? { it.id != entity.id && sets[it.id].intersect?(sets[entity.id]) }
      has_co && graph.ego(entity.id)[:nodes].size <= 1
    end
    assert_empty empties.map(&:name), "every entity named with another must show a neighbourhood"
  end
end
