# frozen_string_literal: true

require_relative "test_helper"

# What HTM is asked for each kind of filter: the table of the design, line by line
class HtmseekMatchingTest < Minitest::Test
  FACETS = [
    Htmseek::Core::SOURCE,
    Htmseek::Facet.new(key: "room", label: "Room", type: :text, narrow: true),
    Htmseek::Facet.new(key: "year", label: "Year", type: :number),
    Htmseek::Facet.new(key: "bound", label: "Bound", type: :date),
    Htmseek::Facet.new(key: "lent", label: "Lent", type: :boolean),
    Htmseek::Facet.new(key: "keywords", label: "Keywords", type: :list, narrow: true),
    Htmseek::Facet.new(key: "maker", label: "Maker", type: :text, ids: ->(*) { [] })
  ].freeze

  def matching(string, **found)
    Htmseek::Matching.new(Htmseek::Query.read(string), facets: FACETS, found: found.transform_keys { Htmseek::Query::Filter.read(it.to_s) })
  end

  def options(string, **) = matching(string, **).to_a.last.except(:distinct)
  def metadata(string, **) = options(string, **)[:metadata]
  def unknown(string, **) = matching(string, **).unknown.map(&:to_s)

  def test_nothing_is_asked_of_an_empty_query
    assert_equal [ nil, { distinct: "document_id", metadata: {} } ], matching("").to_a
    assert_equal "deep shade", matching("q=deep+shade").to_a.first
  end

  def test_a_value_has_the_type_of_its_facet
    assert_equal({ "room" => "hall", "year" => 1998, "bound" => "1998-04-01", "lent" => false },
                 metadata("f=facet.room.hall&f=facet.year.1998&f=facet.bound.1998-04-01&f=facet.lent.false"))
    assert_equal({ "year" => 1.5 }, metadata("f=facet.year.1.5"))
    assert_equal({ "source_ids" => 3 }, metadata("f=facet.source.3"))
  end

  def test_two_values_are_either_for_a_single_one_and_both_for_a_list
    assert_equal({ "room" => %w[hall attic], "keywords" => [ %w[shade damp] ], "source_ids" => [ [ 3, 4 ] ] },
                 metadata("f=facet.room.hall&f=facet.keywords.shade&f=facet.room.attic&f=facet.keywords.damp&f=facet.source.3&f=facet.source.4"))
    assert_equal({ "keywords" => "shade" }, metadata("f=facet.keywords.shade"))
  end

  def test_every_term_and_every_name_has_to_hold
    asked = options("f=term..beds:north&f=term..tools&f=name.plant.fern&f=name..slug", "name.plant.fern": 7, "name..slug": "slug")

    assert_equal({ metadata: {}, tags: %w[beds:north tools], tag_match: :all, entities: [ 7, "slug" ], entity_match: :all }, asked)
  end

  def test_the_documents_are_those_in_every_list
    assert_equal({ "document_id" => [ 3, 1 ] }, metadata("f=like..9&f=only..1-3-4", "like..9": [ 5, 3, 1 ]))
    assert_equal({ "document_id" => [ 1 ], "room" => "hall" }, metadata("f=facet.maker.Ann&f=only..1-2&f=facet.room.hall", "facet.maker.Ann": [ 1, 7 ]))
  end

  def test_nothing_can_match_when_no_document_is_in_every_list
    apart = matching("f=like..9&f=only..1", "like..9": [ 2 ])

    assert_predicate apart, :nothing?
    assert_empty apart.unknown
    refute_predicate matching("f=only..1"), :nothing?
  end

  def test_what_is_known_to_nobody_is_named
    wrong = %w[term..North+Bed facet.color.red facet.year.soon facet.lent.maybe facet.source.x name.plant.fern like..9 facet.maker.Ann]
    asked = wrong.map { "f=#{it}" }.join("&")

    assert_equal wrong.map { it.tr("+", " ") }, unknown("#{asked}&f=facet.room.hall&f=term..x")
    assert_predicate matching("f=facet.color.red"), :nothing?
    assert_equal %w[room], matching("f=facet.color.red&f=facet.room.hall&f=like..9").open_columns.map(&:name)
  end

  def test_the_years_are_whole_ones_and_only_of_what_has_a_date
    asked = options("y=1998-2005")

    assert_equal [ Time.new(1998), Time.new(2005, 12, 31, 23, 59, 59) ], asked[:timeframe].minmax
    assert_equal({ "dated" => true }, asked[:metadata])
    assert_equal [ Time.new(1), 2005 ], options("y=-2005")[:timeframe].then { [ it.begin, it.end.year ] }
    assert_equal [ 1998, 9999 ], options("y=1998-")[:timeframe].then { [ it.begin.year, it.end.year ] }
  end

  def test_which_facets_a_second_value_would_widen
    chosen = matching("f=facet.room.hall&f=facet.keywords.shade&f=facet.year.1998&f=facet.maker.Ann", "facet.maker.Ann": [ 1 ])

    assert_equal %w[room year], chosen.open_columns.map(&:name)
  end
end
