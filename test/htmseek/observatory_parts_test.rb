# frozen_string_literal: true

require_relative "pins/pins_helper"

# The slice and the charts of Htmseek::Observatory, each on its own
class HtmseekObservatoryPartsTest < Minitest::Test
  include PinWorld

  Charts  = Htmseek::Observatory
  Article = Data.define(:id, :topic, :year)
  Entity  = Data.define(:id, :name, :type)

  def filter(from: nil, to: nil, topic: nil, type: nil) = Charts::Filter.new(from:, to:, topic:, type:)
  def slice(data = HtmseekTestRows.dataset, **)           = Charts::Slice.new(data, filter(**))
  def naming(id, *articles, name: "n#{id}")             = Charts::Naming.new(entity: Entity.new(id, name, "gene"), articles:)
  def article(id, topic = 0, year = 2020)               = Article.new(id, topic, year)

  # ── the slice ──
  def test_a_filter_leaves_out_what_is_nil
    assert filter.fits?(article(1, 5, nil))
    assert filter(from: 2020, to: 2020).fits?(article(1))
    refute filter(from: 2021).fits?(article(1))
    refute filter(to: 2019).fits?(article(1))
    refute filter(to: 2019).fits?(article(1, 0, nil))
    refute filter(topic: 1).fits?(article(1))
    assert_equal [ true, false, true ], [ filter(type: "gene").of_type?("gene"), filter(type: "gene").of_type?(nil), filter.of_type?("disease") ]
  end

  def test_the_slice_knows_what_its_articles_name
    assert_equal [ [ 1, [ 1 ] ], [ 2, [ 1 ] ], [ 3, [ 1 ] ] ], slice.namings.map { [ it.id, it.article_ids ] }.sort
    assert_equal [ 3 ], slice(type: "gene").namings.map(&:id)
    assert_empty slice(to: 2020).namings
  end

  def test_the_slice_has_the_topics_of_its_articles_only
    assert_equal [ 2 ], slice(to: 2020).topics.flat_map(&:article_ids)
  end

  def test_headings_are_mesh_tags_only
    assert_equal({ 1 => [ 1 ], 3 => [ 1, 2 ] }, slice.headings.transform_keys(&:id))
    assert_equal [ 3 ], slice.headings_of(slice.dataset.article(2)).map(&:id)
  end

  def test_a_heading_in_two_branches_is_one_term
    data = PinWorld.dataset(tags: [ tag(1, "a:sleep"), tag(2, "b:sleep") ], taggings: { 1 => [ 1, 2 ], 2 => [ 2 ] })

    assert_equal [ { id: 1, name: "sleep", articles: [ 1, 2 ] } ], slice(data).heading_terms
  end

  def test_everywhere_is_more_than_a_third
    third = slice(PinWorld.dataset(articles: [ 1, 2, 3 ]))

    assert_equal [ false, true ], [ third.everywhere?(1), third.everywhere?(2) ]
  end

  # ── years and topics ──
  def test_years_without_articles_are_there_too
    years = Charts::Timeline.years([ article(1, 0, 2018), article(2, 0, 2020) ])

    assert_equal [ [ 2018, [ 1 ] ], [ 2019, [] ], [ 2020, [ 2 ] ] ], years.map(&:values)
    assert_empty Charts::Timeline.years([])
  end

  def test_the_oldest_topic_comes_first
    dated = [ article(1, 0, 2020), article(2, 1, 2010), article(3, 1, 2011), article(4, 2, 2020) ]

    assert_equal [ [ 1, 2010.5 ], [ 0, 2020.0 ], [ 2, 2020.0 ] ], Charts::Timeline.topics(dated).map(&:values)
    assert_equal({ topic: 1, year: 2011, articles: [ 3 ] }, Charts::Timeline.cells(dated)[2])
  end

  # ── the grid ──
  def test_an_entity_is_at_home_in_the_topic_that_names_it_most_and_of_equals_the_first
    assert_equal 1, Charts::EntityGrid::Spread.of(naming(1, article(1, 0), article(2, 1), article(3, 1))).home
    assert_equal 0, Charts::EntityGrid::Spread.of(naming(1, article(1, 1), article(2, 0))).home
  end

  def test_one_in_more_than_four_topics_and_ten_articles_has_no_home_and_leads
    wide = Charts::EntityGrid::Spread.of(naming(1, *(1..11).map { article(it, it % 5) }))
    few  = Charts::EntityGrid::Spread.of(naming(1, *(1..10).map { article(it, it % 5) }))

    assert_predicate wide, :homeless?
    refute_predicate few, :homeless?
    assert_equal [ [ -1, -11, "n1" ], [ 4, -10, "n1" ] ], [ wide.rank([ 9, 8, 7, 6, 1 ]), few.rank([ 9, 8, 7, 6, 0 ]) ]
  end

  # ── the ring ──
  def test_links_need_enough_shared_articles
    one, two, three = article(1), article(2), article(3)
    links = Charts::Ring.links([ naming(1, one, two), naming(2, one, two, three), naming(3, three) ], 2)

    assert_equal [ { a: 1, b: 2, articles: [ 1, 2 ] } ], links
    assert_equal [ 2, 1 ], Charts::Ring.tied([ naming(1, one, two), naming(2, one, two, three), naming(3, three) ], links, 5).map(&:id)
    assert_empty Charts::Ring.links_among(links, [ 1 ])
  end

  # ── lists ──
  def test_journals_without_a_name_are_together_and_a_subtitle_is_left_out
    journal = Data.define(:id, :journal)
    found   = Charts::Tables.journals([ journal.new(1, nil), journal.new(2, "Eye : the journal"), journal.new(3, nil) ])

    assert_equal [ [ "No journal given", [ 1, 3 ] ], [ "Eye", [ 2 ] ] ], found[:rows].map { it.values_at(:name, :articles) }
    assert_equal [ 2, 1 ], found.values_at(:count, :once)
  end

  def test_bands_without_an_entity_are_left_out
    bands = Charts::Tables.bands("gene", [ naming(1, article(1)), naming(2, article(1)), naming(3, article(1), article(2), article(3)) ])

    assert_equal [ [ "1 article", 0, 2, 3, [ 1 ] ], [ "3 or more", 2, 1, 3, [ 1, 2, 3 ] ] ], bands.map { it.values_at(:band, :order, :count, :of, :articles) }
  end

  # ── change ──
  def test_the_risen_come_first_and_the_most_fallen_last
    terms = [ [ "a", 1 ], [ "b", -4 ], [ "c", 3 ], [ "d", -1 ], [ "e", 2 ] ].map { |name, change| { name:, change:, chance: 0.5 } }

    assert_equal %w[c e d b], Charts::Change.most_changed(terms, 2).map { it[:name] }
  end

  def test_a_term_is_compared_over_both_halves
    found = Charts::Change.compared({ id: 1, name: "a", articles: [ 1, 2, 3, 13 ] }, [ (1..10).to_a, (11..20).to_a ])

    assert_equal [ 3, 1, -2, false ], found.values_at(:early, :late, :change, :unlikely)
  end

  def test_with_too_few_articles_there_are_no_halves
    assert_equal({ halves: nil }, Charts::Change.of(slice))
  end

  def test_change_over_sixteen_articles
    articles = (1..16).map { HtmseekTestRows.article(it, "Article #{it}", occurred_at: Time.new(2000 + it, 1, 2)) }
    data     = PinWorld.dataset(articles:, entities: [ entity(1, "new") ], mentions: (9..16).to_h { [ it, [ 1 ] ] }, tags: [ tag(5, "a:b") ], taggings: { 1 => [ 5 ] })
    change   = Charts::Change.of(slice(data))

    assert_equal [ { size: 8, from: "2001-01-02", to: "2008-01-02" }, { size: 8, from: "2009-01-02", to: "2016-01-02" } ], change[:halves]
    assert_equal [ 0.1, 0.0 ], change[:headings_each]
    assert_equal [ [ 1, 0, 8, 8, true ] ], change[:entities][:rows].map { it.values_at(:id, :early, :late, :change, :unlikely) }
    assert_equal %i[id name articles early late change chance unlikely], change[:entities][:rows].first.keys
    assert_equal 0, change[:mesh][:compared]
  end

  # ── headings ──
  def test_a_place_is_shared_out_by_size
    assert_equal [ [ 0.0, 0.75 ], [ 0.75, 1.0 ] ], Charts::Headings.parts([ 3, 1 ], 0.0, 1.0)
    assert_empty Charts::Headings.parts([], 0.2, 0.4)
  end

  def test_paths_lead_from_the_root_down
    assert_equal [ [], %w[a], %w[a b] ], Charts::Headings.paths(%w[a b])
    assert_equal({ id: "a:down-syndrome", up: "a", name: "Down syndrome", depth: 2 }, Charts::Headings.title(%w[a down-syndrome]))
  end

  def test_as_many_articles_are_in_the_order_of_their_names
    nodes = { %w[b] => { articles: [ 1 ] }, %w[a] => { articles: [ 2 ] }, %w[c] => { articles: [ 1, 2 ] } }

    assert_equal [ [ %w[c], 2 ], [ %w[a], 1 ], [ %w[b], 1 ] ], Charts::Headings.largest_first(nodes.keys, nodes).to_a
  end

  # ── people ──
  def test_each_name_is_beside_the_keys_of_the_others
    assert_equal({ "Ann Lee" => [ "chen b", "ray c" ], "Bo Chen" => [ "lee a" ], "Cy Ray" => [ "lee a" ] },
                 Charts::People.beside([ [ "Ann Lee", "Bo Chen" ], [ "Ann Lee", "Cy Ray" ] ]))
  end

  def test_given_names
    people = Charts::People

    assert people.same_given?("ann", "a")
    refute people.same_given?("ann", "amy")
    assert people.left_out_in_front?(%w[nienke], %w[f nienke])
    refute people.left_out_in_front?(%w[n], %w[f n])
  end

  def test_joining_moves_every_member
    group = { 1 => [ 1 ], 2 => [ 2, 3 ] }.then { { 1 => it[1], 2 => it[2], 3 => it[2] } }
    Charts::People.join(group, group[1], group[2])

    assert_equal [ [ 1, 2, 3 ] ], group.values.uniq(&:object_id)
  end

  # ── meaning ──
  def test_agreement_is_the_share_whose_nearest_has_their_topic
    data   = HtmseekTestRows.dataset
    field  = Data.define(:spots, :near, :faithful) { def nearest(id, among:) = (near & among).find { it != id } }.new({ 1 => [ 0, 0 ], 2 => [ 1, 1 ] }, [ 1, 2 ], 1.0)
    topics = data.articles.map(&:topic)

    assert_equal topics.uniq.one? ? 1.0 : 0.0, Charts::Meaning.new(slice(data), field).map[:agree]
  end
end
