require "test_helper"

# Who may do what: everybody reads, an account manages
class AccessTest < ActionDispatch::IntegrationTest
  # Every other route must ask for a login, so a new one is closed until it is listed here
  OPEN = %w[
    htmseek#show htmseek#vendor sessions#new sessions#create
    api/htmseek#names api/htmseek#status api/htmseek#overview api/graphs#show api/graphs#export api/things#show
    api/observatory#charts api/observatory#meaning
    api/knowledge#meta api/knowledge#graph_view api/knowledge#relations api/knowledge#leads api/knowledge#ego api/knowledge#edge api/knowledge#matrix
    api/authors#index
    api/searches#choices api/searches#create
    api/questions#create api/questions#follow api/questions#stop api/questions#current api/questions#index api/questions#show
    api/missing#show
  ].freeze

  test "everything that is not open asks for a login" do
    closed = Rails.application.routes.routes.reject do |route|
      name = route.defaults.values_at(:controller, :action).join("#")
      OPEN.include?(name) || name == "#" || name.start_with?("rails/", "turbo/", "active_storage/", "action_mailbox/")
    end
    assert_operator closed.size, :>, 25
    closed.each do |route|
      path = route.path.spec.to_s.delete_suffix("(.:format)").gsub(/:\w+/, "1")
      process(route.verb.downcase.to_sym, path)
      path.start_with?("/api") ? assert_response(401, "#{route.verb} #{path}") : assert_redirected_to(new_session_path, "#{route.verb} #{path}")
    end
  end

  test "HTMseek opens without a login, with Memory and Feeds hidden" do
    get root_path
    assert_response :success
    assert_select "#rail-graph"
    assert_select "#rail-memory, #rail-feeds", 0
    sign_in
    get root_path
    assert_select "#rail-memory"
    assert_select "#rail-feeds"
  end

  test "a visitor may ask only a few questions an hour, an account as many as it likes" do
    ask = -> { post("/api/ask", params: { question: " " }.to_json, headers: { "CONTENT_TYPE" => "application/json" }) }
    5.times { ask.call && assert_response(400) }
    ask.call
    assert_response 429
    sign_in
    ask.call
    assert_response 400
  end

  test "a visitor sees their own questions and the kept ones only" do
    Dir.mktmpdir do |folder|
      before, Htmseek::Crew.pages = Htmseek::Crew.pages, Htmseek::Crew::Pages.new(folder)
      ids = %w[20260101-120000-aaaaaa 20260101-120001-bbbbbb]
      Htmseek::Crew.pages.save({ id: ids[0], question: "Private?", state: "answered" })
      Htmseek::Crew.pages.save({ id: ids[1], question: "Kept?", state: "answered", kept: 7 })
      get "/api/ask/pages"
      assert_equal [ "Kept?" ], response.parsed_body.map { it["question"] }
      get "/api/ask/pages/#{ids[0]}"
      assert_response 404
      sign_in
      get "/api/ask/pages"
      assert_equal 2, response.parsed_body.size
    ensure
      Htmseek::Crew.pages = before
    end
  end

  test "requests that make no sense are refused in words" do
    get "/api/articles/12345678901234567890"
    assert_response 404
    get "/api/nothing"
    assert_equal "There is nothing here.", response.parsed_body["error"]
    post "/api/search", params: %({"q":"#{"a" * Api::BaseController::LARGEST_BODY}"}), headers: { "CONTENT_TYPE" => "text/plain" }
    assert_response 413
    post "/api/search", params: "{nonsense", headers: { "CONTENT_TYPE" => "application/json" }
    assert_response 400
    get "/vendor/..%2F..%2FGemfile"
    assert_response 404
  end

  test "every view gets its data" do
    skip "htmseek_test is not there or empty" if (Htmseek::Dataset.current.articles.empty? rescue true)

    id = Htmseek::Dataset.current.articles.first.id
    paths = %w[names status overview graph observatory/charts observatory/meaning search/choices ask/current ask/pages
               knowledge/meta knowledge/graph knowledge/relations knowledge/leads knowledge/matrix]
    [ *paths, "articles/#{id}", "topics/0" ].each { get("/api/#{it}") && assert_response(:success, it) }
    sign_in
    %w[ask/runs memory/caretakers memory/health memory/closeness memory/life memory/notes memory/proposals].each { get("/api/#{it}") && assert_response(:success, it) }
  end

  test "another site cannot write" do
    ActionController::Base.allow_forgery_protection = true
    post "/api/search", params: { q: "x" }.to_json, headers: { "CONTENT_TYPE" => "application/json" }
    assert_response 403
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
