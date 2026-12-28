# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Knowledge::Graph#rank_leads, through the leads of a built graph
class KnowledgeLeadsPinTest < Minitest::Test
  Entity = Data.define(:id, :name, :type, :article_ids, :proposition_ids)
  Topic  = Data.define(:id, :article_ids)

  # All the graph asks of a dataset. No propositions, so only co-mentions count.
  World = Data.define(:entities, :articles, :topics) do
    def domain = Htmseek::Biomedical::DOMAIN
    def propositions = []
    def proposition(_id) = nil
    def entity(id) = entities.find { it.id == id }
  end

  # @param named [Hash{String => Array<Integer>}] entity => its articles, out of 40
  def graph(named, topics: (1..40).map { [ it ] })
    HTM::SequelConfig.establish_connection! unless HTM::SequelConfig.db
    entities = named.each_with_index.map { |(name, ids), i| Entity.new(id: i + 1, name:, type: "disease", article_ids: ids, proposition_ids: []) }
    Htmseek::Knowledge::Graph.build(World.new(entities:, articles: (1..40).to_a, topics: topics.each_with_index.map { |ids, i| Topic.new(id: i, article_ids: ids) }))
  end

  # alpha and omega never meet; "rare" (4 articles) and "common" (6) each join them
  def two_bridges
    { "alpha" => [ 1, 2, 11, 12 ], "omega" => [ 3, 4, 13, 14 ], "rare" => [ 1, 2, 3, 4 ], "common" => [ 11, 12, 13, 14, 15, 16 ] }
  end

  def pair(leads, from, to) = leads.find { [ it[:a][:name], it[:c][:name] ].sort == [ from, to ].sort }

  def test_a_lead_counts_each_bridge_the_rarer_the_more
    lead = pair(graph(two_bridges).leads, "alpha", "omega")

    assert_equal (1.0 / Math.log(6) + 1.0 / Math.log(8)).round(3), lead[:strength]
    assert_equal [ [ "rare", [ 1, 2 ], [ 3, 4 ] ], [ "common", [ 11, 12 ], [ 13, 14 ] ] ], lead[:via].map { [ it[:entity][:name], it[:ab], it[:bc] ] }
    assert_equal %i[a c strength via], lead.keys
    assert_equal [ 1, "alpha", "disease", 4 ], lead[:a].values_at(:id, :name, :type, :articles)
  end

  # The network gives the neighbours of the middle in no order of their ids
  def test_each_side_of_a_bridge_has_the_evidence_of_its_own_end
    named  = { "alpha" => [ 1, 2 ], "omega" => [ 3, 4 ], "bridge" => [ 1, 2, 3, 4 ] }
    corpus = Htmseek::Knowledge::Corpus.new(graph(named).instance_variable_get(:@parts).corpus.dataset)
    leads  = Htmseek::Knowledge::Leads.new(corpus, { 1 => [ 3 ], 2 => [ 3 ], 3 => [ 2, 1 ] }, nil)
    ends, bridge = leads.bridges_over(3).sole

    assert_equal [ [ 1, 2 ], [ 1, 2 ], [ 3, 4 ] ], [ ends, bridge.ab, bridge.bc ]
  end

  def test_the_strongest_lead_comes_first
    named = two_bridges.merge("gamma" => [ 21, 22 ], "delta" => [ 23, 24 ], "weak" => [ 21, 22, 23, 24 ])
    leads = graph(named).leads

    assert_equal leads.map { it[:strength] }, leads.map { it[:strength] }.sort.reverse
    # the two bridges never meet either, so they are a lead of their own, through alpha and omega
    assert_equal [ %w[rare common], %w[alpha omega], %w[gamma delta] ], leads.map { |lead| lead.values_at(:a, :c).map { it[:name] } }
    assert_equal [ 1.116, 1.039, 0.558 ], leads.map { it[:strength] }
  end

  def test_no_lead_between_names_that_are_one_within_the_other_or_of_one_topic
    inside = { "anemia" => [ 1, 2 ], "sickle anemia" => [ 3, 4 ], "bridge" => [ 1, 2, 3, 4 ] }
    plain  = { "alpha" => [ 1, 2 ], "omega" => [ 3, 4 ], "bridge" => [ 1, 2, 3, 4 ] }

    assert_nil pair(graph(inside).leads, "anemia", "sickle anemia")
    refute_nil pair(graph(plain).leads, "alpha", "omega")
    assert_nil pair(graph(plain, topics: [ [ 1, 2, 3, 4 ] ]).leads, "alpha", "omega")
  end

  def test_an_entity_in_more_than_eight_articles_bridges_nothing
    named = { "alpha" => [ 1, 2 ], "omega" => [ 3, 4 ], "hub" => (1..9).to_a }

    assert_nil pair(graph(named).leads, "alpha", "omega")
  end

  def test_no_more_than_sixty_leads
    named = (1..12).to_h { [ "spoke#{it.to_s.rjust(2, '0')}", [ (2 * it) - 1, 2 * it ] ] }
    named.merge!((0..2).to_h { |i| [ "hub#{i}", named.values[(i * 4)...((i * 4) + 4)].flatten ] })
    named.merge!("wide" => [ 1, 3, 5, 7, 9, 11, 13, 15 ])

    assert_operator graph(named).leads.size, :<=, 60
  end
end
