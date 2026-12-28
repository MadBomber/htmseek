require "test_helper"

class CollectionsControllerTest < ActionDispatch::IntegrationTest
  test "the address of HTMseek leads to the collection of the last visit, else to the first" do
    make_collection("Aardvarks")
    get root_path
    assert_redirected_to "/c/aardvarks"
    get collection_path(fixture_collection)
    get root_path
    assert_redirected_to "/c/down-syndrome-research"
  end

  test "without any collection it leads to the list, which says so" do
    Collection.dataset.update(public: false)
    get root_path
    assert_redirected_to collections_path
    follow_redirect!
    assert_select "h2", "Nothing is open to visitors"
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
    assert_select "option[value=biomedical]"
    assert_select "input[type=radio][value=false][checked]"
    post collections_path, params: { collection: { name: "Sleep", domain: "biomedical", public: "false" } }
    assert_redirected_to "/c/sleep/sources"
    follow_redirect!
    assert_select "h1", "Sources"
    assert_select "details.switch summary", "Sleep"
    assert_equal [ "biomedical", false ], Collection.first(slug: "sleep").then { [ it.domain, it.public ] }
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
    assert_select "#collection_#{old.id} dd.bad", "General. The plugin of its domain, gone, is missing"
    get collection_path(old)
    assert_response :success
    assert_equal "gone", manifest["collection"]["domain"]
  end

  test "the page carries what its scripts have to know" do
    get collection_path(fixture_collection)
    assert_equal({ "slug" => "down-syndrome-research", "name" => "Down syndrome research", "domain" => "biomedical", "public" => true, "path" => "/c/down-syndrome-research", "answers" => "atlas" }, manifest["collection"])
    assert_equal %w[collection facets kinds longest_question themes views vocabularies wording], manifest.keys.sort
    assert_equal 1, manifest["kinds"].find { it["type"] == "disease" }["place"]
  end

  test "a name cannot break out of the page's data" do
    evil = make_collection("</script><b>x")
    get collection_path(evil)
    assert_not_includes response.body, "</script><b>x"
    assert_equal "</script><b>x", manifest["collection"]["name"]
  end

  private
    def manifest = JSON.parse(css_select("script#htmseek").first.text)
end
