require "test_helper"
require_relative "../../support/accepts_a_query"

# What is called by the words of a search, which are looked for in the texts only
class CalledTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery

  test "a value of a facet, a tag and a name in the texts are found by their names, each with its filter" do
    assert_equal [ [ "hall", 5, "facet.room.hall" ] ], called("hall")
    assert_includes called("north bed"), [ "North bed", 4, "term..beds:north" ]
    assert_includes called("slug"), [ "slug", 2, "name.pest.slug" ]
    assert_includes called("damp"), [ "damp", 3, "facet.keywords.damp" ]
  end

  test "the number is what one gets with the filter in the place of the words" do
    %w[hall slug damp north].each do |words|
      found = called(words)
      assert_predicate found, :any?, words
      found.each { |_, count, filter| assert_equal count, total("f=#{CGI.escape(filter)}"), filter }
    end
  end

  test "what else narrows the search still does, and what that leaves nothing of is not offered" do
    assert_equal [ [ "slug", 2, "name.pest.slug" ] ], called("slug", "&f=facet.room.hall")
    assert_empty called("slug", "&f=facet.room.cellar")
    assert_empty called("hall", "&f=facet.room.hall"), "it is chosen already"
  end

  test "case and accents do not matter, and the beginning of a word will do when no whole word fits" do
    assert_equal called("hall"), called("HÁLL")
    assert_equal called("hall"), called("hal")
    assert_empty called("ha"), "too short for a beginning"
    assert_empty called("all"), "a word begins where it begins"
  end

  test "signs in the words are no pattern, and a question is no name" do
    [ ".*", "(hall", "h.ll", "\\m", "a", "what is the best thing that grows in the hall" ].each { assert_empty called(it) - called("hall"), it }
    assert_empty called(".*")
    assert_empty called("h.ll")
  end

  test "another name of a thing counts when it is all of the words" do
    id = HTM.db[:entities].where(namespace: @shelf.namespace, name: "slug").get(:id)
    HTM.db[:entity_aliases].insert(entity_id: id, alias: "Garden snail")

    assert_includes called("garden snail").map(&:last), "name.pest.slug"
    assert_not_includes called("snail").map(&:last), "name.pest.slug"
  end

  test "no model is asked, also of a search by meaning, and without words there is nothing" do
    assert_equal called("hall"), called("hall", "&m=1")
    get at("/api/called", @shelf)
    assert_empty JSON.parse(response.body)["called"]
  end

  test "of the spellings that a facet takes for one, one is offered, and not too many of a kind" do
    set  = Htmseek::ResultSet.new(Htmseek::Query.new(words: "lee"), @shelf)
    make = ->(text, mentions, of: "Authors", said: nil) { Htmseek::ResultSet::Called::Candidate.new(text:, of:, mentions:, said:, filter: nil) }
    all  = [ make.("A Lee", 2, said: %w[a b]), make.("Ann Lee", 3, said: %w[a b]), make.("Bo Lee", 1), make.("Cy Lee", 1), make.("Lee", 1, of: "Room") ]

    assert_equal [ "Lee", "Ann Lee", "Bo Lee" ], Htmseek::ResultSet::Called.new(set, nil).chosen(all).map(&:text)
  end

  private
    # @return [Array<Array>] text, count and filter of each
    def called(words, more = "")
      get at("/api/called?q=#{CGI.escape(words)}#{more}", @shelf)
      assert_response :success
      JSON.parse(response.body)["called"].map { it.values_at("text", "count", "filter") }
    end

    def total(query)
      get at("/api/results?#{query}", @shelf)
      JSON.parse(response.body)["total"]
    end
end
