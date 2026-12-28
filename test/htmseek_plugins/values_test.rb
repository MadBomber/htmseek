# frozen_string_literal: true

require_relative "plugin_helper"

class PluginValuesTest < Minitest::Test
  include PluginFixtures

  def test_a_document_needs_a_title_and_a_text_only
    document = Htmseek::Document.new(title: "A", text: "a")

    assert_equal [ nil, nil, {}, [], [], [], {} ], document.to_h.except(:title, :text).values
    assert_raises(ArgumentError) { Htmseek::Document.new(title: "A") }
    assert_raises(ArgumentError) { Htmseek::Document.new(title: "A", text: "a", pmid: 1) }
  end

  def test_what_is_left_out_has_a_harmless_value
    assert_equal [ nil, nil, false ], Htmseek::Entry.new(key: "a").to_h.values.drop(1)
    assert_equal [ nil ], Htmseek::Enrichment.new.to_h.values.uniq
    assert_equal [], Htmseek::Person.new(name: "Ann").places
  end

  def test_a_source_that_says_too_little_about_itself
    info = Htmseek::SourceInfo.new(kind: "Pub Med", title: " ", description: "x", noun: "x", where_label: "x", key_scope: :world, every: 0)

    assert_equal [ "kind must be lower case letters, digits and _", "title is empty", "key_scope must be one of collection, source", "every must be more than 0 hours" ],
                 info.problems
  end

  def test_an_enricher_that_says_something_impossible_about_itself
    info = Htmseek::EnricherInfo.new(name: "x", title: "", description: "x", kinds: [], batch: 0, every: 0)

    assert_equal 4, info.problems.size
    assert_empty enricher_class("x").about.problems
  end

  def test_an_enricher_is_needed_unless_it_says_otherwise = assert(enricher_class("x").new.needs?(nil))

  def test_a_domain_of_three_words_has_neutral_wording_and_no_relations
    plain = Htmseek::Domain.new(name: "a", title: "A", profiles: %w[a])

    assert_equal "documents", plain.wording.documents
    assert_empty plain.relations.cues
    assert_equal [ [], %w[a] ], [ plain.files, plain.bundled ]
  end

  def test_a_view_suits_a_collection_by_domain_and_kinds
    assert view("a.b").suits?("sea", [])
    refute view("a.b", domain: "land").suits?("sea", [])
    refute view("a.b", kinds: %w[waves]).suits?("sea", %w[shelf])
  end
end

class FacetTest < Minitest::Test
  include PluginFixtures

  FITTING = { text: "x", list: %w[x], number: 2.5, date: Date.new(2024, 5, 1), boolean: false }.freeze
  UNFIT   = { text: 1, list: [ 1 ], number: "2024", date: "2024-05-01", boolean: "true" }.freeze

  def test_values_fit_their_type
    assert(FITTING.all? { |type, value| facet("x", type).fits?(value) })
    assert(UNFIT.none? { |type, value| facet("x", type).fits?(value) })
    refute facet("x", :number).fits?(Float::NAN)
    assert facet("x", :number).fits?(nil)
  end

  def test_a_value_is_read_from_the_facets_or_worked_out
    document = Htmseek::Document.new(title: "A", text: "a", facets: { "room" => "hall" }, people: [ Htmseek::Person.new(name: "Ann") ])

    assert_equal "hall", facet("room").value(document)
    assert_equal [ "Ann" ], facet("authors", :list, read: -> { it.people.map(&:name) }).value(document)
  end

  def test_a_date_is_stored_as_text = assert_equal([ "2024-05-01", 3 ], [ Htmseek::Facet.stored(FITTING[:date]), Htmseek::Facet.stored(3) ])

  def test_what_is_not_possible
    assert_match(/reserved/, facet("kind").problems.join)
    assert_match(/unknown type/, facet("x", :colour).problems.join)
    assert_match(/without %s/, facet("x", address: "https://a.example").problems.join)
    assert_match(/not lower case/, facet("Key X").problems.join)
  end
end
