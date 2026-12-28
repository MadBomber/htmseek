require "test_helper"
require_relative "../../support/accepts_a_query"

class DrawingsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/drawing"

  test "the documents, and what two or more of them have" do
    answer = ask_with("f=facet.room.hall")

    assert_equal [ 5, false, 60, 0 ], answer.values_at("total", "too_many", "limit", "left_out")
    assert_equal ids(:ferns, :hostas, :mosses, :lilies, :roses).sort, answer["documents"].pluck("id").sort
    assert_equal [ "Ferns", "1998-04-01" ], answer["documents"].find { it["id"] == ids(:ferns).first }.values_at("title", "date")
    slug = thing(answer, "name.pest.slug")
    assert_equal [ "name", "pest", "Pests", "slug", ids(:ferns, :hostas).sort ], [ *slug.values_at("kind", "group", "label", "text"), slug["documents"].sort ]
    assert_equal [ "term", "Beds", "tag", 2 ], thing(answer, "term..beds:north").then { [ *it.values_at("kind", "label", "token"), it["documents"].size ] }
    assert_equal ids(:ferns, :hostas, :roses).sort, thing(answer, "facet.authors.Ann")["documents"].sort, "a list without narrow"
    assert_equal ids(:ferns, :hostas).sort, thing(answer, "facet.keywords.shade")["documents"].sort
    assert_empty answer["shared"].select { it["documents"].size < 2 || it["documents"].uniq != it["documents"] }
    assert_nil thing(answer, "facet.room.hall"), "what is chosen joins nothing"
  end

  test "the sources are named" do
    listed = thing(ask_with("q=shade"), "facet.source.#{@main.id}")

    assert_equal [ "Source", @main.name ], listed.values_at("label", "text")
  end

  test "what all have is left out unless the documents are few" do
    assert_nil thing(ask_with("f=only..#{ids(:ferns, :hostas, :mosses, :ivies).join("-")}"), "facet.source.#{@main.id}")
    assert thing(ask_with("f=only..#{ids(:ferns, :hostas).join("-")}"), "name.pest.slug")
  end

  test "what a shared thing joins is what choosing it leaves" do
    answer = ask_with("q=shade")

    assert_includes answer["shared"].pluck("kind").uniq, "term"
    answer["shared"].each do |one|
      assert_equal one["documents"].size, ask_with("q=shade&#{URI.encode_www_form(f: one["filter"])}")["total"], one["filter"]
    end
  end

  test "a term has what is filed below it" do
    north = thing(ask_with(""), "term..beds:north")

    assert_includes north["documents"], ids(:ivies).first, "filed under the east corner, which is below"
  end

  test "above the limit there are no documents, but filters that bring it under" do
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    answer = ask_with("")

    assert_equal [ 12, true, 10 ], answer.values_at("total", "too_many", "limit")
    assert_nil answer["documents"]
    assert_not_empty answer["suggestions"]
    answer["suggestions"].each do |one|
      assert_operator one["count"], :<=, 10
      assert_equal one["count"], ask_with(URI.encode_www_form(f: one["filter"]))["total"], one["filter"]
    end
  end

  test "at the limit it is drawn" do
    Htmseek::Settings.set("core", "graph_limit", 12, by: "me@example.org")

    assert_equal 12, ask_with("")["documents"].size
  end

  test "of two with the same text one is drawn" do
    Htmseek::Shelf.items["twin"] = Htmseek::Shelf.items["ferns"].merge(isbn: "isbn-twin")
    read(@main)
    ferns, twin = Document.where(collection_id: @shelf.id, title: "Ferns").order(:id).all
    assert_equal ferns.node_ids, twin.node_ids, "one memory"
    answer = ask_with("f=facet.room.hall")
    drawn = answer["documents"].pluck("id")

    assert_equal [ 5, 5 ], [ drawn.size, drawn.uniq.size ]
    assert_empty answer["shared"].flat_map { it["documents"] } - drawn
    assert_empty answer["shared"].reject { it["documents"] == it["documents"].uniq }
  end

  test "a long document is one, with what all its pieces name" do
    long = shelve_long
    answer = ask_with("f=facet.room.hall")

    assert_equal 1, answer["documents"].pluck("id").count(long.id)
    assert_includes thing(answer, "name.plant.fern")["documents"], long.id
  end

  private
    def thing(answer, filter) = answer["shared"].find { it["filter"] == filter }
end
