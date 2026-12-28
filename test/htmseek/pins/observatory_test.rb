# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Observatory#ring and #map
class ObservatoryPinTest < Minitest::Test
  include PinWorld

  # @param named [Hash{String => Array<Integer>}] entity name => the articles that name it
  def charts(named, articles:, types: {})
    entities = named.keys.each_with_index.map { |name, i| entity(i + 1, name, types.fetch(name, "disease")) }
    mentions = (1..articles).to_h { |id| [ id, named.values.each_index.select { named.values[it].include?(id) }.map { it + 1 } ] }
    Htmseek::Observatory.new(PinWorld.dataset(articles: (1..articles).to_a, entities:, mentions:))
  end

  # "all" is in more than a third of nine articles; "lone" shares only one
  def nine
    charts({ "all" => [ 1, 2, 3, 4 ], "bb" => [ 1, 2, 3 ], "aa" => [ 1, 2 ], "gg" => [ 2, 3 ], "lone" => [ 3, 9 ], "once" => [ 5 ] },
           articles: 9, types: { "gg" => "gene" })
  end

  def test_the_ring_as_a_whole
    assert_equal(
      { nodes: [ { id: 2, name: "bb", type: "disease", articles: [ 1, 2, 3 ] },
                { id: 3, name: "aa", type: "disease", articles: [ 1, 2 ] },
                { id: 4, name: "gg", type: "gene", articles: [ 2, 3 ] } ],
        links: [ { a: 2, b: 3, articles: [ 1, 2 ] }, { a: 2, b: 4, articles: [ 2, 3 ] } ],
        everywhere: [ { id: 1, name: "all", count: 4 } ] },
      nine.ring
    )
  end

  def test_an_entity_without_a_link_is_not_on_the_ring
    ring = nine.ring(shared: 3)

    assert_equal [ [], [] ], ring.values_at(:nodes, :links)
    assert_equal [ "all" ], ring[:everywhere].map { it[:name] }
  end

  def test_over_the_limit_the_most_named_then_most_tied_stay_and_links_to_the_others_go
    ring = nine.ring(limit: 2)

    assert_equal %w[bb aa], ring[:nodes].map { it[:name] }
    assert_equal [ { a: 2, b: 3, articles: [ 1, 2 ] } ], ring[:links]
  end

  def test_with_five_articles_or_fewer_nothing_is_everywhere
    ring = charts({ "one" => [ 1, 2, 3, 4, 5 ], "two" => [ 1, 2 ] }, articles: 5).ring

    assert_empty ring[:everywhere]
    assert_equal %w[one two], ring[:nodes].map { it[:name] }
  end

  def test_a_third_exactly_is_not_everywhere
    ring = charts({ "one" => [ 1, 2 ], "two" => [ 1, 2 ] }, articles: 6).ring

    assert_empty ring[:everywhere]
  end

  # ── the map ──

  FakeField = Data.define(:spots, :near, :faithful) do
    def nearest(id, among:) = among.include?(near[id]) ? near[id] : nil
  end

  def test_the_map_as_a_whole
    charts = charts({}, articles: 3)
    topics = charts.articles.map(&:topic)
    field  = FakeField.new(spots: { 1 => [ 0.0, 1.0 ], 2 => [ 1.0, 0.0 ] }, near: { 1 => 2 }, faithful: 0.6666)
    agree  = topics[0] == topics[1] ? 1.0 : 0.0

    assert_equal(
      { points: [ { article: 1, title: "Article 1", year: 2020, journal: "Blood", topic: topics[0], x: 0.0, y: 1.0 },
                 { article: 2, title: "Article 2", year: 2020, journal: "Blood", topic: topics[1], x: 1.0, y: 0.0 } ],
        without: 1, faithful: 0.67, agree: },
      charts.map(field)
    )
  end

  def test_the_nearest_is_looked_for_among_all_articles_of_the_dataset_not_only_the_slice
    data = PinWorld.dataset(articles: [ 1, 2 ].map { HtmseekTestRows.article(it, "Article #{it}", occurred_at: Time.new(2018 + it, 1, 1)) })
    map  = Htmseek::Observatory.new(data, from: 2020).map(FakeField.new(spots: { 2 => [ 0.5, 0.5 ] }, near: { 2 => 1 }, faithful: 1.0))

    assert_equal [ 2 ], map[:points].map { it[:article] }
    refute_nil map[:agree]
  end

  def test_a_map_without_points
    assert_equal({ points: [], without: 3, faithful: 1.0, agree: nil }, charts({}, articles: 3).map(FakeField.new(spots: {}, near: {}, faithful: 1.0)))
  end
end
