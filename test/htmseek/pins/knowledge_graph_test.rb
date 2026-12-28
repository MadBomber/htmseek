# frozen_string_literal: true

require_relative "pins_helper"

# What Htmseek::Knowledge::Graph answers, from rows made here
class KnowledgeGraphPinTest < Minitest::Test
  include PinDatabase

  Entity      = Data.define(:id, :name, :type, :article_ids, :proposition_ids)
  Proposition = Data.define(:id, :text, :article_id, :entity_ids)

  World = Data.define(:entities, :articles, :topics, :propositions) do

    def domain = Htmseek::Biomedical::DOMAIN
    def entity(id) = entities.find { it.id == id }
    def proposition(id) = propositions.find { it.id == id }
  end

  # Two articles say that cytarabine treats leukemia and name GATA1 too, in
  # no sentence with them; "alone" is in no article with another
  def with_graph
    in_memory do
      @ids = { "cytarabine" => "chemical", "leukemia" => "disease", "GATA1" => "gene", "alone" => "gene" }.to_h do |name, type|
        [ name, insert(:entities, name: "#{name} #{@namespace}", entity_type: type, namespace: @namespace) ]
      end
      @facts = [ fact("Cytarabine treats leukemia.", 1, %w[cytarabine leukemia]), fact("Cytarabine treats leukemia in children.", 2, %w[cytarabine leukemia]) ]
      @graph = Htmseek::Knowledge::Graph.build(world)
      yield
    end
  end

  def fact(text, article, names)
    id = insert_node("#{text} #{article}")
    names.each do |name|
      surface = text[/#{name}/i]
      insert(:node_entities, node_id: id, entity_id: @ids[name], surface_text: surface, start_offset: text.index(surface))
    end
    Proposition.new(id:, text:, article_id: article, entity_ids: @ids.values_at(*names))
  end

  def world
    articles = { "cytarabine" => [ 1, 2 ], "leukemia" => [ 1, 2 ], "GATA1" => [ 1, 2 ], "alone" => [ 3 ] }
    entities = @ids.map { |name, id| Entity.new(id:, name:, type: { "cytarabine" => "chemical", "leukemia" => "disease" }.fetch(name, "gene"), article_ids: articles[name], proposition_ids: []) }
    World.new(entities:, articles: (1..6).to_a, topics: [], propositions: @facts)
  end

  def id(name) = @ids.fetch(name)

  def test_a_relation_read_twice_has_two_pieces_of_evidence
    with_graph do
      assert_equal [ { subject: id("cytarabine"), predicate: "treats", object: id("leukemia"), evidence: 2, propositions: @facts.map(&:id), articles: [ 1, 2 ], negated: false } ],
                   @graph.relations
      assert_equal({ note: Htmseek::Knowledge::METHOD_NOTE, tried: Htmseek::Biomedical::DOMAIN.relations.tried, readable: true, typed: 2, relations: 1 }, @graph.precision)
      assert_equal 1, @graph.predicates.find { it[:name] == :treats || it[:name].to_s == "treats" }[:count]
    end
  end

  def test_the_view_draws_what_the_filters_leave
    with_graph do
      view = @graph.view
      assert_equal [ id("cytarabine"), id("leukemia"), id("GATA1") ].sort, view[:nodes].map { it[:id] }.sort
      assert_equal 1, view[:typed].size
      assert_equal 1, view[:truncated]

      assert_empty @graph.view(min_evidence: 3)[:typed]
      assert_empty @graph.view(predicate: "causes")[:nodes]
      assert_empty @graph.view(predicate: "treats")[:untyped]
      assert_empty @graph.view(untyped: false)[:untyped]
      assert_equal 2, @graph.view(limit: 2)[:nodes].size
    end
  end

  def test_the_neighbourhood_of_an_entity
    with_graph do
      ego = @graph.ego(id("cytarabine"))

      assert_equal id("cytarabine"), ego[:center][:id]
      assert_equal 1, ego[:typed].size
      assert_equal [ { a: id("cytarabine"), b: id("GATA1"), evidence: 2, articles: [ 1, 2 ], sentence: false } ], ego[:untyped]
      assert_nil ego[:empty_note]
      assert_equal "This entity is never named with another in the corpus.", @graph.ego(id("alone"))[:empty_note]
      assert_nil @graph.ego(-1)
    end
  end

  def test_the_evidence_of_a_relation_marks_both_mentions
    with_graph do
      found = @graph.evidence(id("cytarabine"), "treats", id("leukemia"))

      assert_equal [ false, [ 1, 2 ] ], found.values_at(:negated, :articles)
      assert_equal({ proposition: @facts.first.id, article: 1, text: "Cytarabine treats leukemia.", subject: { surface: "Cytarabine", at: 0 },
                     object: { surface: "leukemia", at: 18 }, negated: false }, found[:sentences].first)
      assert_empty @graph.evidence(id("leukemia"), "treats", id("cytarabine"))[:sentences]
    end
  end

  def test_the_evidence_of_a_pair_is_its_shared_articles_either_way_round
    with_graph do
      one = @graph.cooccurrence_evidence(id("cytarabine"), id("leukemia"))

      assert_equal one, @graph.cooccurrence_evidence(id("leukemia"), id("cytarabine"))
      assert_equal [ 1, 2 ], one[:articles]
      assert_equal [ 0, [] ], @graph.cooccurrence_evidence(id("alone"), id("leukemia")).values_at(:npmi, :articles)
      assert_equal({ id: -1, name: "entity -1", type: "other", articles: 0 }, @graph.cooccurrence_evidence(-1, id("alone"))[:a])
    end
  end

  def test_the_matrix_of_two_types
    with_graph do
      matrix = @graph.matrix("chemical", "disease")

      assert_equal [ [ id("cytarabine") ], [ id("leukemia") ] ], [ matrix[:rows], matrix[:cols] ].map { |list| list.map { it[:id] } }
      assert_equal [ { row: id("cytarabine"), col: id("leukemia"), value: 2, articles: [ 1, 2 ], predicate: "treats", typed: true } ], matrix[:cells]
      assert_equal({ rows: [], cols: [], cells: [] }, @graph.matrix("species", "disease"))
    end
  end

  def test_the_graph_is_built_once_for_a_dataset_and_again_for_another
    HTM::SequelConfig.establish_connection! unless HTM::SequelConfig.db
    empty = -> { PinWorld.dataset(articles: []) }
    first = empty.()
    built = Htmseek::Knowledge.for(first)

    assert_same built, Htmseek::Knowledge.for(first)
    refute_same built, Htmseek::Knowledge.for(empty.())
  end
end
