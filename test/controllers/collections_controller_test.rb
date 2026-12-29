require "test_helper"
require "support/queries"
require "support/shelves"

class CollectionsControllerTest < ActionDispatch::IntegrationTest
  include Queries
  include Shelves

  test "the address of HTMseek leads to the collection of the last visit" do
    make_collection("Aardvarks")
    get collection_path(fixture_collection)
    get root_path
    assert_redirected_to "/c/down-syndrome-research"
  end

  test "before the first visit it leads to the only collection there is to see, and to the list of several" do
    make_collection("Hidden", public: false)
    get root_path
    assert_redirected_to "/c/down-syndrome-research"
    make_collection("Aardvarks")
    get root_path
    assert_redirected_to collections_path
    sign_in
    Collection.dataset.exclude(slug: "aardvarks").update(public: false)
    get root_path
    assert_redirected_to collections_path, "who is signed in sees the private ones too"
  end

  test "who signed out is not led to the private one of the last visit" do
    hidden = make_collection("Hidden", public: false)
    sign_in
    get collection_path(hidden)
    get root_path
    assert_redirected_to collection_path(hidden)
    delete session_path
    get root_path
    assert_redirected_to collection_path(fixture_collection)
  end

  test "without any collection it leads to the list, which says what comes next" do
    Collection.dataset.update(public: false)
    get root_path
    assert_redirected_to collections_path
    follow_redirect!
    assert_select "h2", "Nothing is open to visitors"
    assert_select ".empty a", "Sign in"

    Collection.dataset.delete
    sign_in
    get collections_path
    assert_select ".empty a[href='#{new_collection_path}']", "New collection"
    User.update_all(admin: false)
    get collections_path
    assert_select ".empty a", 0
    assert_select ".empty p", /administrator/
  end

  test "old addresses of the feeds lead to the sources" do
    %w[/feeds /feeds/new /feeds/3/edit].each do |path|
      get path
      assert_redirected_to "/c/down-syndrome-research/sources"
    end
  end

  test "a new one is made with a name and a domain, private unless one says otherwise" do
    sign_in
    get new_collection_path
    assert_select "option[value=ward]"
    assert_select "input[type=radio][value=false][checked]"
    post collections_path, params: { collection: { name: "Sleep", domain: "ward", public: "false" } }
    assert_redirected_to "/c/sleep/sources"
    follow_redirect!
    assert_select "h1", "Sources"
    assert_select "details.switch summary", "Sleep"
    assert_equal [ "ward", false ], Collection.first(slug: "sleep").then { [ it.domain, it.public ] }
  end

  test "what is wrong is said" do
    sign_in
    post collections_path, params: { collection: { name: "", domain: "waves", public: "true" } }
    assert_response :unprocessable_content
    assert_select ".errors li", 2
  end

  test "one whose domain is gone is shown with a warning and can be opened" do
    old = make_collection("Old")
    HTM.db[:htmseek_collections].where(id: old.id).update(domain: "gone")
    get collections_path
    assert_select "#collection_#{old.id} td.bad", "General. The plugin of its domain, gone, is missing"
    get collection_path(old)
    assert_response :success
    assert_equal "gone", manifest["collection"]["domain"]
  end

  test "the page carries what its scripts have to know" do
    get collection_path(fixture_collection)
    assert_equal({ "slug" => "down-syndrome-research", "name" => "Down syndrome research", "domain" => fixture_collection.domain, "public" => true, "path" => "/c/down-syndrome-research", "answers" => "atlas" }, manifest["collection"])
    assert_equal %w[collection facets graph_limit kinds longest_question themes views vocabularies wording], manifest.keys.sort
    assert_equal 1, manifest["kinds"].find { it["type"] == "disease" }["place"]
  end

  test "a name cannot break out of the page's data" do
    evil = make_collection("</script><b>x")
    get collection_path(evil)
    assert_not_includes response.body, "</script><b>x"
    assert_equal "</script><b>x", manifest["collection"]["name"]
  end

  test "the list says of each its domain, sources, documents and readers" do
    garden = make_collection("Beds", domain: "garden", public: false)
    @source = attach_shelf(collection: garden)
    attach_shelf(collection: garden, where: "attic")
    put(ferns: "Shade.")
    read
    sign_in
    get collection_path(garden)
    get collections_path
    assert_equal [ "Beds you are here", "Garden", "2 · Shelf", "1", "Signed in only", "Change" ], css_select("#collection_#{garden.id} td").map { it.text.squish }
    assert_select "aside form.form input[type=submit][value='Create, then attach sources']"
  end

  test "a visitor sees the public ones only, and no form" do
    hidden = make_collection("Hidden", public: false)
    get collections_path
    assert_select "#collection_#{fixture_collection.id}"
    assert_select "#collection_#{hidden.id}", 0
    assert_select "aside form, th:nth-child(6), a[href$='collections/new'], a[href$='/edit']", 0
    assert_not_includes response.body, "Hidden"
  end

  test "who is no administrator sees no form, and makes and changes nothing" do
    mine = make_collection("Mine", public: false)
    sign_in_as_somebody
    get collections_path
    assert_select "#collection_#{mine.id}"
    assert_select "aside form, a[href$='collections/new'], a[href$='/edit']", 0
    [ [ :get, new_collection_path ], [ :post, collections_path ], [ :get, edit_collection_path(mine) ], [ :patch, change_collection_path(mine) ] ].each do |verb, path|
      process verb, path, params: { collection: { name: "Taken", domain: "general", public: "true" } }
      assert_response :forbidden, "#{verb} #{path}"
    end
    assert_equal [ "Mine", false ], mine.refresh.then { [ it.name, it.public ] }
    assert_nil Collection.first(name: "Taken")
  end

  test "another name keeps the address, and the revision stays the import's" do
    sleep = make_collection("Sleep", public: false)
    sign_in
    get edit_collection_path(sleep)
    assert_select "input[name='collection[name]'][value=Sleep]"
    assert_select "code", "/c/sleep"
    assert_select "select[name^=collection]", 0
    HTM.db[:htmseek_collections].where(id: sleep.id).update(revision: 41)
    patch change_collection_path(sleep), params: { collection: { name: " Rest ", domain: "garden" } }
    assert_redirected_to collections_path
    assert_equal [ "Rest", "sleep", "general", 41 ], sleep.refresh.then { [ it.name, it.slug, it.domain, it.values[:revision] ] }
  end

  test "a name that is taken, or none, is said, and nothing changes" do
    make_collection("Taken")
    mine = make_collection("Mine")
    sign_in
    [ "taken", "" ].each do |name|
      patch change_collection_path(mine), params: { collection: { name: } }
      assert_response :unprocessable_content
      assert_select ".errors li", 1
      assert_select "details.switch summary", "Mine"
    end
    assert_equal "Mine", mine.refresh.name
  end

  test "one whose domain is gone can still be renamed" do
    old = make_collection("Old")
    HTM.db[:htmseek_collections].where(id: old.id).update(domain: "gone")
    sign_in
    patch change_collection_path(old), params: { collection: { name: "Older" } }
    assert_redirected_to collections_path
    assert_equal "Older", old.refresh.name
  end

  test "who sees it cannot be left out of what is sent" do
    mine = make_collection("Mine", public: false)
    sign_in
    patch change_collection_path(mine), params: { collection: { public: "" } }
    assert_response :unprocessable_content
    assert_select ".errors li", "Say who sees it"
    post collections_path, params: { collection: { name: "New", domain: "general", public: "" } }
    assert_response :unprocessable_content
    assert_equal [ false, nil ], [ mine.refresh.public, Collection.first(name: "New") ]
  end

  test "to open one to visitors is asked for first" do
    mine = make_collection("Mine", public: false)
    @source = attach_shelf(collection: mine)
    put(ferns: "Shade.")
    read
    sign_in
    patch change_collection_path(mine), params: { collection: { name: "Mine", public: "true" } }
    assert_response :unprocessable_content
    assert_select ".notice p", /Visitors can then read its 1 document, and the answers that were kept,/
    assert_not mine.refresh.public
    patch change_collection_path(mine), params: { confirmed: 1, collection: { name: "Mine", public: "true" } }
    assert_redirected_to collections_path
    assert mine.refresh.public
    patch change_collection_path(mine), params: { collection: { name: "Mine", public: "true" } }
    assert_redirected_to collections_path
  end

  test "made private, a visitor gets the same answer as for none" do
    mine = make_collection("Mine")
    sign_in
    patch change_collection_path(mine), params: { collection: { public: "false" } }
    follow_redirect! # else what it says is still to be read, by whoever comes next
    delete session_path
    answers = [ "mine", "none" ].map do |slug|
      [ collection_path(slug), collection_sources_path(slug), edit_collection_path(slug) ].map do |path|
        get path
        [ response.status, response.location ]
      end
    end
    assert_equal answers.first, answers.last
    assert_equal [ 404, 404, 302 ], answers.first.map(&:first)
    get collections_path
    assert_not_includes response.body, "Mine"
  end

  test "the switch says the domain of the open collection and who sees it" do
    sign_in
    get collection_sources_path(make_collection("Beds", domain: "garden", public: false))
    assert_equal %w[garden private], css_select("#bar .of-collection span").map(&:text)
    get collection_path(make_collection("Open"))
    assert_equal %w[general public], css_select("#bar .of-collection span").map(&:text)
    get collections_path
    assert_select ".of-collection", 0
  end

  test "the list asks as much for ten collections as for one" do
    sign_in
    add = ->(name) { attach_shelf(collection: make_collection(name)) }
    one = queries { get collections_path }.size
    10.times { add.call("c#{it}") }
    assert_equal one, queries { get collections_path }.size
  end

  private
    def manifest = JSON.parse(css_select("script#htmseek").first.text)

    def sign_in_as_somebody
      User.create!(email_address: "other@example.org", password: "long enough", admin: false)
      post session_path, params: { email_address: "other@example.org", password: "long enough" }
    end
end
