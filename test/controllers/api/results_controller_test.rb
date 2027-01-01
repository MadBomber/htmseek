require "test_helper"
require_relative "../../support/accepts_a_query"

class ResultsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/results"

  HIT = %w[id title address date year venue kind passage marks pieces].freeze

  test "a page of results has all that is drawn" do
    answer = ask_with("q=shade&f=facet.room.hall")

    assert_equal [ 3, true, 12, 1, 1, 25, "best", [] ], answer.values_at("total", "exact", "of", "page", "pages", "size", "sort", "unknown")
    assert_equal({ "asked" => false, "offered" => true, "trouble" => nil }, answer["meaning"])
    assert_equal({ "graph" => 60, "listed" => 1000 }, answer["limits"])
    assert_equal 3, answer["listed"]
    assert_equal HIT.sort, answer["hits"].first.keys.sort
    assert_includes answer["hits"].first["passage"], [ "shade", true ]
    assert_equal %w[filter of text], answer["hits"].first["marks"].first.keys.sort
  end

  test "a name in the address may be escaped, and is read as the browser reads it" do
    assert_equal [ "q=shade&f=facet.room.hall", 3 ], ask_with("%71=shade&%66=facet.room.hall&%6Ff=x").values_at("query", "total")
    [ "%7=shade", "%FF=shade", "%00q=shade", "%71=shade&q=sun" ].each do |address|
      send_query(address)
      assert_response :bad_request, address
    end
  end

  test "each count has its filter" do
    counts = ask_with("f=facet.room.hall")["counts"]
    room   = counts["facets"].find { it["key"] == "room" }

    assert_equal({ "key" => "room", "type" => "text", "label" => "Room", "of" => "facet.room", "more" => false }, room.except("values"))
    assert_equal({ "text" => "hall", "count" => 5, "filter" => "facet.room.hall", "on" => true }, room["values"].first)
    assert_equal [ [ 1998, 1 ], [ 2001, 2 ], [ 2005, 2 ] ], counts["years"]["now"]
    assert_equal [ [ [ 1998, 3 ], [ 2001, 4 ], [ 2005, 4 ] ], 0 ], counts["years"].values_at("all", "undated")
    assert_equal [ "beds", nil, "Beds" ], counts["terms"].first.values_at("vocabulary", "under", "label")
    assert_equal true, counts["terms"].first["values"].first["below"]
    assert_equal [ %w[plant Plants], %w[pest Pests] ], counts["names"].map { it.values_at("type", "label") }
  end

  test "the piece of a long one is told" do
    shelve_long
    hit = ask_with("q=orchid")["hits"].sole

    assert_equal [ hit["pieces"], true ], [ hit["piece"], hit["pieces"] > 5 ]
  end

  test "another setting is another answer" do
    ask_with("")
    known = { "If-None-Match" => response.headers["ETag"] }
    Htmseek::Settings.set("core", "results_shown", 5, by: "me@example.org")
    send_query("", headers: known)

    assert_response :success
    assert_equal [ 5, 3 ], JSON.parse(response.body).values_at("size", "pages")
  end

  test "a page after the last has nothing on it" do
    assert_equal [ 12, 9, [] ], ask_with("p=9").values_at("total", "page", "hits")
  end
end

class ValuesControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/values?of=facet.keywords"

  # @return [Array] text => count
  def values(address) = ask_at(address)["values"].to_h { it.values_at("text", "count") }

  def ask_at(address)
    get "/c/#{@shelf.slug}/api/values?#{address}"
    JSON.parse(response.body)
  end

  test "all of a facet, and those with a text" do
    assert_equal [ 8, 1 ], values("of=facet.keywords").then { [ it.size, it["none"] ] }
    assert_equal({ "sun" => 3 }, values("of=facet.keywords&like=SU"))
    assert_equal({ "shade" => 1 }, values("f=facet.room.attic&of=facet.keywords&like=sha"))
  end

  test "what is below a term, a first level, and the names of a type" do
    assert_equal({ "East corner" => 2 }, values("of=term..beds:north"))
    assert_equal({ "North bed" => 4, "South bed" => 3 }, values("of=term.beds."))
    assert_equal({ "fern" => 1 }, values("of=name.plant&like=fer"))
  end

  test "what cannot be counted by is not there" do
    [ "of=facet.colour", "of=term.trees.", "of=term..Not a term", "of=name.", "of=weather", "", "of[]=facet.room" ].each do |address|
      ask_at(address)
      assert_response :not_found, address
    end
  end
end

class CloseControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery

  setup do
    # Clover and Thyme are near what is asked, Ferns has the word itself
    BOOKS.each_key { mean(it, 9 => 1.0) }
    { ferns: 0.99, clover: 0.95, thyme: 0.9, beets: 0.5 }.each { |key, near| mean(key, 1 => near, 2 => Math.sqrt(1 - (near**2))) }
    @asked = []
  end

  def ask(address, path = "close", broken: false, slug: @shelf.slug)
    model  = ->(text) { (@asked << text) && broken ? raise("refused") : [ 1.0, *Array.new(1999, 0.0) ] }
    before = HTM.config.embedding_generator
    HTM.config.embedding_generator = model
    get "/c/#{slug}/api/#{path}?#{address}"
    JSON.parse(response.body)
  ensure
    HTM.config.embedding_generator = before
    reset_breakers
  end

  def titles(answer) = answer["hits"].map { it["title"] }

  test "what is close in meaning and does not have the words, the closest first" do
    answer = ask("q=deep+shade")

    assert_equal [ %w[Clover Thyme], "q=deep+shade", nil ], [ titles(answer), *answer.values_at("query", "trouble") ]
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_equal %w[Thyme], titles(ask("q=shade&f=facet.keywords.sun"))
  end

  test "nothing without words, or when it is in the set, or switched off; and no model is asked" do
    assert_empty titles(ask("f=facet.room.hall"))
    assert_empty titles(ask("q=shade&m=1"))
    assert_empty titles(ask("q=shade&f=facet.colour.red"))
    Htmseek::Settings.set("core", "search_by_meaning", false, by: "me@example.org")
    assert_empty titles(ask("q=shade"))
    assert_empty @asked
  end

  test "how close it has to be is a setting" do
    Htmseek::Settings.set("core", "meaning_from", 93, by: "me@example.org")
    assert_equal %w[Clover], titles(ask("q=deep+shade"))
  end

  test "taken in, it is counted with the rest" do
    words, both = [ "q=deep+shade", "q=deep+shade&m=1" ].map { ask(it, "results") }

    assert_equal [ 1, 3 ], [ words, both ].map { it["total"] }
    assert_equal %w[Clover Ferns Thyme], titles(both).sort
    assert_equal({ "asked" => true, "offered" => false, "trouble" => nil }, both["meaning"])
    assert_equal 2, both["counts"]["facets"].find { it["key"] == "room" }["values"].find { it["text"] == "attic" }["count"]
  end

  test "a model that does not answer costs only what is close" do
    answer = ask("q=deep+shade", broken: true)
    assert_equal [ 200, [], true ], [ response.status, answer["hits"], answer["trouble"].include?("does not answer") ]

    answer = ask("q=deep+shade&m=1", "results", broken: true)
    assert_equal [ 200, 1, %w[Ferns] ], [ response.status, answer["total"], titles(answer) ]
    assert_match(/does not answer/, answer["meaning"]["trouble"])
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "it has the limit of what asks a model" do
    Htmseek::Settings.set("core", "visitor_searches", 2, by: "me@example.org")
    ask("q=shade")
    ask("q=shade&m=1", "results")
    assert_response :success
    ask("q=shade")
    assert_response :too_many_requests
    ask("q=shade", "results")
    assert_response :success
  end

  test "of a private collection it is as one that does not exist, and it says nothing of another" do
    private_one, missing = %w[attic nowhere].map { |slug| ask("q=shade", slug:).then { [ response.status, it ] } }
    assert_equal [ 404, missing ], [ private_one.first, private_one ]
    HTM.db[:nodes].where(namespace: @attic.namespace).update(embedding: "{1:1}/2000")
    assert_equal %w[Clover Thyme], titles(ask("q=deep+shade"))
  end
end
