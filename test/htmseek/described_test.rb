# frozen_string_literal: true

require_relative "test_helper"

# A stored document by the facets that are declared for its kind
class HtmseekDescribedTest < Minitest::Test
  Row = Htmseek::Described::Row

  FACETS = [
    Htmseek::Core::SOURCE,
    Htmseek::Facet.new(key: "court", label: "Court", type: :text, narrow: true, address: "https://courts.example/%s"),
    Htmseek::Facet.new(key: "heard", label: "Heard on", type: :date),
    Htmseek::Facet.new(key: "appealed", label: "Appealed", type: :boolean),
    Htmseek::Facet.new(key: "judges", label: "Judges", type: :list, read: ->(document) { document.people.map(&:name) }),
    Htmseek::Facet.new(key: "weekday", label: "Weekday", type: :text, read: ->(document) { document.facets["heard"]&.strftime("%A") })
  ].freeze

  Registry = Data.define(:facets) { def facets_for(kinds:) = kinds == [ "case" ] ? facets : [] }

  def described = Htmseek::Described.new(registry: Registry.new(FACETS))

  def row(**) = Row.new(kind: "case", title: "A v B", facets: { "court" => "High/Court 1", "heard" => "2026-03-02", "appealed" => false }, details: { "people" => [ { "name" => "Ann" } ] }, source_ids: [ 4 ], **)

  def test_a_facet_that_is_worked_out_is_told_what_the_source_gave_with_dates_as_dates
    assert_equal({ "court" => "High/Court 1", "heard" => "2026-03-02", "appealed" => false, "source" => [ "4" ], "judges" => [ "Ann" ], "weekday" => "Monday" }, described.facets(row))
  end

  def test_what_has_no_value_is_left_out
    assert_equal({}, described.facets(Row.new(kind: "case", title: "x")))
    assert_empty described.said("case", {})
  end

  def test_a_value_that_is_none_is_left_out_and_the_others_are_read
    broken = row(facets: { "court" => 5, "heard" => "2024-13", "appealed" => "perhaps" })

    assert_equal({ "court" => "5", "source" => [ "4" ], "judges" => [ "Ann" ] }.sort, described.facets(broken).sort)
  end

  def test_a_facet_that_cannot_be_worked_out_is_left_out_and_told_once
    told    = []
    facets  = [ Htmseek::Facet.new(key: "bad", label: "Bad", type: :text, read: ->(_) { raise "it broke" }), Htmseek::Facet.new(key: "odd", label: "Odd", type: :number, read: ->(_) { [] }), FACETS[1] ]
    subject = Htmseek::Described.new(registry: Registry.new(facets))

    HTM.logger.stub(:warn, ->(text) { told << text }) { 2.times { assert_equal({ "court" => "High/Court 1" }, subject.facets(row)) } }
    assert_equal 1, told.size
    assert_match(/bad.*it broke/, told.first)
  end

  def test_a_facet_that_nobody_declared_is_not_among_them
    assert_equal %w[source judges], described.facets(row(facets: { "enrichment" => { "embedding" => 1 }, "x" => "y" })).keys
  end

  # ── what a source brings ──
  def test_what_is_received_is_made_into_its_type
    given = { "court" => 5, "heard" => "2026-03-02T10:00:00Z", "appealed" => "true", "judges" => "Ann", "x" => { "y" => 1 } }

    assert_equal [ { "court" => "5", "heard" => "2026-03-02", "appealed" => true, "judges" => [ "Ann" ], "x" => { "y" => 1 } }, [] ], described.received("case", given)
  end

  def test_what_cannot_be_is_not_stored_but_noted
    kept, notes = described.received("case", { "heard" => "2024-13", "appealed" => "perhaps", "court" => nil })

    assert_equal({ "court" => nil }, kept)
    assert_equal [ "Heard on was left out: \"2024-13\" is no date.", "Appealed was left out: \"perhaps\" is no yes or no." ], notes
  end

  def test_the_facets_as_somebody_reads_them
    said = described.said("case", described.facets(row)).to_h { [ it[:label], it[:values] ] }

    assert_equal [ "Court", "Heard on", "Appealed", "Judges", "Weekday" ], said.keys, "the sources have numbers, not names"
    assert_equal [ { text: "High/Court 1", address: "https://courts.example/High/Court%201" } ], said["Court"]
    assert_equal [ { text: "no", address: nil } ], said["Appealed"]
  end

  def test_the_venue_is_the_first_text_to_narrow_by
    assert_equal "High/Court 1", described.venue("case", described.facets(row))
    assert_nil described.venue("letter", { "court" => "x" })
  end

  def test_a_title_is_taken_off_only_when_it_is_a_line_of_its_own
    assert_equal [ "Text.", "A v B is heard.", "" ], [ "A v B\n\nText.", "A v B is heard.", "A v B" ].map { row(text: it).body }
  end

  def test_rows_of_the_database_know_their_sources
    rows = Htmseek::Described.rows(documents: [ { id: 1, kind: "case", key: "k", title: "T", facets: nil, details: nil }, { id: 2, kind: "case", key: "l", title: "U" } ],
                                   listings: [ { document_id: 1, source_id: 7 }, { document_id: 1, source_id: 8 } ])

    assert_equal [ [ 7, 8 ], [] ], rows.values_at(1, 2).map(&:source_ids)
    assert_equal [ {}, "" ], [ rows[1].facets, rows[1].text ]
  end
end
