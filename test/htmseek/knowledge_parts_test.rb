# frozen_string_literal: true

require_relative "test_helper"

# What Htmseek::Knowledge::Graph is put together from, each part on its own
class HtmseekKnowledgePartsTest < Minitest::Test
  include Htmseek::Knowledge

  Entity      = Data.define(:id, :name, :type, :article_ids)
  Proposition = Data.define(:id, :text, :article_id, :entity_ids)
  Topic       = Data.define(:id, :article_ids)

  World = Data.define(:entities, :propositions, :topics) do
    def entity(id) = entities.find { it.id == id }
    def proposition(id) = propositions.find { it.id == id }
  end

  # 1 and 2 meet in article 1, 2 and 3 in article 2; 1 and 3 never do
  def world(propositions: [], topics: [])
    entities = [ Entity.new(1, "alpha", "gene", [ 1 ]), Entity.new(2, "beta", "disease", [ 1, 2 ]), Entity.new(3, "gamma", "gene", [ 2 ]) ]
    World.new(entities:, propositions:, topics:)
  end

  def wording = Htmseek::Biomedical::DOMAIN.relations
  def corpus(**) = Corpus.new(world(**))
  def mention(id, surface, text, type = "disease") = Mention.new(entity_id: id, type:, surface:, at: text.index(surface))

  def pair(text, first, second, *types)
    Pair.new(text:, first: mention(1, first, text, types[0] || "disease"), second: mention(2, second, text, types[1] || "disease"))
  end

  def relation(subject, object, evidence, predicate = "has_phenotype") = { subject:, predicate:, object:, evidence: }
  def edge(one, other, articles = [ 1, 2 ]) = Cooccurrence::Edge.new(a: one, b: other, npmi: 0.5, articles:)

  # ── corpus ──
  def test_who_shares_articles
    assert_equal [ true, false, false ], [ corpus.meet?(1, 2), corpus.meet?(1, 3), corpus.meet?(1, 99) ]
    assert_equal Set[2], corpus.shared(3, 2)
    assert_equal [ 1, 3 ], corpus.of_type(:gene)
    assert_empty corpus.articles_of(99)
  end

  def test_who_is_named_in_one_sentence
    named = corpus(propositions: [ Proposition.new(5, "", 1, [ 1, 2, 99 ]), Proposition.new(6, "", 1, [ 1 ]) ])

    assert_equal Set[1, 2], named.sentence_mates(1)
    assert_empty named.sentence_mates(3)
  end

  # ── a pair and its wording ──
  def test_the_words_between
    pair = pair("Asthma very often causes eczema.", "Asthma", "eczema")

    assert_equal " very often causes ", pair.between
    refute_predicate pair, :far_apart?
    assert_predicate pair("Asthma one two three four five six seven eczema.", "Asthma", "eczema"), :far_apart?
  end

  def test_the_one_studied_comes_first_in_a_cohort
    assert_equal [ 1, 2 ], pair("Patients with trisomy had leukemia.", "trisomy", "leukemia").studied(wording.cohort).map(&:entity_id)
    assert_equal [ 2, 1 ], pair("Leukemia in trisomy patients.", "Leukemia", "trisomy").studied(wording.cohort).map(&:entity_id)
    assert_equal [ 1, 2 ], pair("Trisomy patients with leukemia.", "Trisomy", "leukemia").studied(wording.cohort).map(&:entity_id)
  end

  def test_no_cohort
    assert_nil pair("Trisomy and leukemia.", "Trisomy", "leukemia").studied(wording.cohort)
    assert_nil pair("DiGeorge and Down patients.", "DiGeorge", "Down").studied(wording.cohort)
    assert_nil pair("Patients with trisomy rather than leukemia.", "trisomy", "leukemia").studied(wording.cohort)
    assert_nil pair("Patients with trisomy had cytarabine.", "trisomy", "cytarabine", "disease", "chemical").studied(wording.cohort)
  end

  def test_what_cannot_be_read
    refute_predicate pair("Myeloid leukemia, not leukemias.", "Myeloid leukemia", "leukemia"), :readable?
    refute_predicate pair("those with asthma or eczema, those without asthma", "asthma", "eczema"), :readable?
    assert Pair.part?("anemia", "sickle anemia")
    refute Pair.part?("anemia", "anemias")
    refute Pair.part?("flu", "bird flu")
  end

  def test_negation_does_not_mind_capitals
    assert Rules.new(wording).negated?("did NOT treat")
    refute Rules.new(wording).negated?("treats")
  end

  # ── readings and relations ──
  def test_a_reading_keeps_where_it_was_read
    text    = "Cytarabine treats beta."
    dataset = world(propositions: [ Proposition.new(5, text, 9, [ 1, 2 ]) ])
    rows    = { 5 => [ { entity_id: 1, surface_text: "Cytarabine", start_offset: nil }, { entity_id: 2, surface_text: "beta", start_offset: 18 },
                       { entity_id: 77, surface_text: "treats", start_offset: 11 } ] }
    reading = Readings.new(dataset, rows, extractor: Extractor.new(wording, allows: ->(*) { true })).all.sole

    assert_equal [ 1, :treats, 2 ], reading.relation
    assert_equal({ proposition: 5, article: 9, text:, subject: { surface: "Cytarabine", at: 0 }, object: { surface: "beta", at: 18 }, negated: false },
                 reading.sentence(dataset))
  end

  def test_a_relation_is_negated_when_every_reading_is
    read = ->(article_id, negated) { Reading.new(subject_id: 1, object_id: 2, predicate: :treats, negated:, proposition_id: article_id * 10, article_id:, spans: []) }

    assert_equal [ { subject: 1, predicate: "treats", object: 2, evidence: 2, propositions: [ 10, 20 ], articles: [ 1, 2 ], negated: false } ],
                 Relations.group([ read.(1, true), read.(2, false) ])
    assert Relations.group([ read.(1, true) ]).first[:negated]
  end

  def test_of_two_directions_the_surer_stays_and_of_equals_none
    sure, unsure, treats = relation(1, 2, 3), relation(2, 1, 1), relation(2, 1, 1, "treats")

    assert_equal [ sure, treats ], Relations.resolve_directions([ sure, unsure, treats ], "has_phenotype")
    assert_equal [ treats ], Relations.resolve_directions([ relation(1, 2, 1), unsure, treats ], "has_phenotype")
    assert_equal [ unsure ], Relations.resolve_directions([ unsure ], "has_phenotype")
  end

  # ── graph arithmetic ──
  def test_adjacency_has_both_directions_once_and_the_lonely_too
    assert_equal({ 1 => [ 2 ], 2 => [ 1 ], 3 => [] }, Analysis.adjacency([ 1, 2, 3 ], [ [ 1, 2 ], [ 2, 1 ] ]))
  end

  def test_relabel_says_whether_a_label_changed
    label = { 1 => 1, 2 => 2 }

    assert Analysis.relabel([ [ 1, [ 2 ] ], [ 2, [ 1 ] ] ], label)
    assert_equal({ 1 => 2, 2 => 2 }, label)
    refute Analysis.relabel([ [ 1, [ 2 ] ], [ 2, [ 1 ] ] ], label)
  end

  def test_dependencies_of_a_path
    paths = ShortestPaths.new(1, { 1 => [ 2 ], 2 => [ 1, 3 ], 3 => [ 2 ], 4 => [] })

    assert_equal({ 3 => 0.0, 2 => 1.0, 1 => 2.0 }, paths.dependencies)
  end

  def test_an_edge_needs_more_than_chance
    assert_nil Cooccurrence.edge([ 1, 2 ], [ 1 ], [ 5, 2 ], 10)
    assert_equal [ 1, 2 ], Cooccurrence.edge([ 1, 2 ], [ 4, 3 ], [ 2, 2 ], 10).ends
    assert_equal({ a: 1, b: 2, npmi: 0.5, evidence: 2, articles: [ 1, 2 ] }, edge(1, 2).row)
  end

  # ── leads ──
  def leads(corpus = self.corpus) = Leads.new(corpus, { 1 => [ 2 ], 2 => [ 1, 3 ], 3 => [ 2 ] }, nil)

  def test_the_middle_joins_two_that_never_meet
    assert_equal [ [ [ 1, 3 ], Leads::Bridge.new(middle: 2, ab: [ 1 ], bc: [ 2 ]) ] ], leads.bridges_over(2)
    assert_equal [ [ 1, 3 ] ], leads.candidates.keys
    refute leads.apart?([ 1, 2 ])
    refute leads(corpus(topics: [ Topic.new(0, [ 1, 2 ]) ])).apart?([ 1, 3 ])
  end

  def test_a_bridge_needs_two_articles
    sound = ->(ab, bc) { Leads::Bridge.new(middle: 1, ab:, bc:).sound? }

    assert sound.([ 1 ], [ 2 ])
    refute sound.([ 1 ], [ 1 ])
    refute sound.([], [ 1, 2 ])
  end

  def test_a_rarer_bridge_is_stronger
    assert_operator leads.strength([ Leads::Bridge.new(middle: 1, ab: [], bc: []) ]), :>, leads.strength([ Leads::Bridge.new(middle: 2, ab: [], bc: []) ])
  end

  # ── matrix ──
  def test_a_cell_takes_the_larger_of_evidence_and_shared_articles
    matrix = Matrix.new(corpus, [ relation(2, 1, 4, "causes"), relation(1, 2, 3, "treats") ], 5)

    assert_equal({ row: 1, col: 2, value: 4, articles: [ 1 ], predicate: "causes", typed: true }, matrix.cell(1, 2))
    assert_equal({ row: 3, col: 2, value: 1, articles: [ 2 ], predicate: nil, typed: false }, matrix.cell(3, 2))
    assert_nil matrix.cell(1, 1)
    assert_nil matrix.cell(1, 3)
    assert_equal [ 2 ], matrix.fillers("disease", [ 1, 3 ])
  end

  def test_rows_and_columns_go_beside_their_heaviest
    assert_equal [ [ :b, :a ], [ :x, :y ] ], Seriation.order(%i[a b], %i[x y], { %i[a y] => 3, %i[b x] => 2 })
    assert_equal 0, Seriation.heaviest(:a, [], {})
  end

  # ── drawing ──
  def test_the_filter_of_the_view
    filter = ->(**changes) { Drawing::Filter.new(**Drawing::DEFAULTS, **changes) }

    assert filter.().draws?(relation(1, 2, 1))
    refute filter.(min_evidence: 2).draws?(relation(1, 2, 1))
    refute filter.(predicate: "treats").draws?(relation(1, 2, 1))
    assert_equal [ [ 1, 2 ] ], filter.(min_evidence: 2).quiet([ edge(1, 2), edge(1, 3, [ 1 ]) ]).map { it.values_at(:a, :b) }
    assert_empty filter.(untyped: false).quiet([ edge(1, 2) ])
    assert_raises(ArgumentError) { filter.(colour: "red") }
  end

  def test_neighbours_in_a_sentence_come_first
    named = corpus(propositions: [ Proposition.new(5, "", 2, [ 2, 3 ]) ])

    assert_equal [ [ 3, true ], [ 1, false ] ], Drawing.new(named, [], nil).raw_neighbours(2).map { it.values_at(:b, :sentence) }
  end

  def test_a_node_has_its_place_in_the_network
    nodes = Nodes.new(corpus, Network.new([ 1, 2, 3 ], [ relation(1, 2, 1) ], [ edge(2, 3) ]))

    assert_equal({ id: 2, name: "beta", type: "disease", articles: 2, article_ids: [ 1, 2 ], degree: 2, betweenness: 1.0 }, nodes.row(2).except(:community))
    assert_equal({ id: 9, name: "entity 9", type: "other", articles: 0 }, nodes.row(9))
  end
end
