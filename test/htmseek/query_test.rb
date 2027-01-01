# frozen_string_literal: true

require "minitest/autorun"
require "json"
require "open3"
require_relative "../../lib/htmseek/query"

# What the address says, and that Ruby and the browser agree about it
class HtmseekQueryTest < Minitest::Test
  Query  = Htmseek::Query
  Filter = Query::Filter

  CASES = JSON.parse(File.read(File.expand_path("../fixtures/queries.json", __dir__)))

  HALL  = Filter.read("facet.room.hall")
  ATTIC = Filter.read("facet.room.attic")
  FERN  = Filter.read("name.plant.fern")

  def read(string) = Query.read(string)

  def refused(string) = assert_raises(Query::Malformed) { read(string) }.message

  def test_the_cases_that_can_be_read
    CASES.reject { it["malformed"] }.each do |example|
      query = read(example["given"])
      assert_equal example["canonical"], query.to_s, example["given"]
      assert_equal example["fingerprint"], query.fingerprint, example["given"]
      assert_equal query, read(query.to_s), example["given"]
    end
  end

  def test_the_cases_that_cannot
    CASES.select { it["malformed"] }.each do |example|
      assert_match(/\A["A-Z].+\.\z/m, assert_raises(Query::Malformed, example["given"]) { read(example["given"]) }.message)
    end
  end

  def test_the_twin_in_the_browser_agrees
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "query_test.mjs"))

    assert_predicate status, :success?, output
  end

  def test_the_fields
    query = read("q=deep+shade&f=facet.room.hall&f=name.plant.fern&y=1998-&m=1&s=oldest&p=2")

    assert_equal [ "deep shade", [ HALL, FERN ], 1998.., true, :oldest, 2 ], query.deconstruct_keys(nil).values
    assert_equal [ [ 2005..2005, nil..2010 ], [ :facet, "room", "a.b" ] ],
                 [ %w[y=2005 y=-2010].map { read(it).years }, Filter.read("facet.room.a.b").to_h.values ]
  end

  def test_an_address_of_a_request_has_no_encoding
    assert_equal "q=Foug%C3%A8re", read("q=Fougère".b.freeze).to_s
  end

  def test_the_limits
    assert_equal 300, read("q=#{'é' * 300}").words.length
    assert_match "at most 300", refused("q=#{'é' * 301}")
    assert_equal 500, read("f=facet.room.#{'x' * 500}").filters.first.value.length
    refused("f=facet.room.#{'x' * 501}")
    assert_equal 100, read("f=only..#{(1..100).to_a.join('-')}").filters.first.documents.size
    refused("f=only..#{(1..101).to_a.join('-')}")
    assert_equal 20, read((1..20).map { "f=facet.room.#{it}" }.join("&")).filters.size
    assert_match "at most 20", refused((1..21).map { "f=facet.room.#{it}" }.join("&"))
    assert_match "too long", refused("x=#{'x' * 3_999}")
  end

  def test_a_filter_is_added_and_taken_away
    query = read("q=shade&f=facet.room.hall&p=3")

    assert_equal "q=shade&f=facet.room.hall&f=name.plant.fern", query.with(FERN).to_s
    assert_equal "q=shade", query.without(HALL).to_s
    assert_equal [ query.with(FERN), query.without(HALL) ], [ query.toggle(FERN), query.toggle(HALL) ]
    assert_same query, query.with(HALL)
    assert_same query, query.without(FERN)
  end

  def test_one_document_to_be_like_takes_the_place_of_the_other
    assert_equal "f=facet.room.hall&f=like..2", read("f=like..1&f=facet.room.hall").with(Filter.read("like..2")).to_s
  end

  def test_there_is_an_end_to_adding
    full = read((1..20).map { "f=facet.room.#{it}" }.join("&"))
    assert_raises(Query::Malformed) { full.with(HALL) }
  end

  def test_every_change_but_the_page_goes_back_to_page_one
    query = read("q=shade&p=3")

    assert_equal [ 1, 7 ], [ query.in_years(2001..2004).page, query.on_page(7).page ]
    assert_equal "q=shade&y=2001-2004", query.in_years(2001..2004).to_s
    assert_equal "q=shade", query.in_years(nil).to_s
    assert_equal "q=shade&m=1", query.by_meaning(true).to_s
  end

  def test_what_is_the_same_search
    one, other = read("f=facet.room.hall&f=name.plant.fern"), read("f=name.plant.fern&f=facet.room.hall")

    assert_equal one, other
    assert_equal one.hash, other.hash
    refute_equal one.to_s, other.to_s
    refute_equal one, one.on_page(2)
    refute_equal one, "f=facet.room.hall&f=name.plant.fern"
  end

  def test_what_is_in_it
    query = read("f=facet.room.hall&f=facet.room.attic&f=facet.year.1998&f=name.plant.fern")

    assert_equal [ [ HALL, ATTIC ], 3, [ FERN ] ], [ query.filters_of(:facet, "room"), query.filters_of(:facet).size, query.filters_of(:name) ]
    assert query.has?(HALL)
    refute_predicate query, :words?
    refute_predicate query, :empty?
    assert_predicate read("p=2&s=newest&m=1"), :empty?
    refute_predicate read("y=1998"), :empty?
  end
end
