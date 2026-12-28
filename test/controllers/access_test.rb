require "test_helper"

# Who may do what: everybody reads, an account manages
class AccessTest < ActionDispatch::IntegrationTest
  # Every other route must ask for a login, so a new one is closed until it is listed here
  OPEN = %w[
    collections#home collections#feeds collections#index themes#show
    htmseek#show htmseek#vendor sessions#new sessions#create
    api/htmseek#names api/htmseek#status api/htmseek#overview api/graphs#show api/graphs#export api/things#show api/documents#history api/documents#version
    api/observatory#charts api/observatory#meaning api/observatory#facet
    api/knowledge#meta api/knowledge#graph_view api/knowledge#relations api/knowledge#leads api/knowledge#ego api/knowledge#edge api/knowledge#matrix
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
      path = route.path.spec.to_s.gsub(/\(.*?\)\z/, "").sub(":collection", fixture_collection.slug).gsub(/:\w+/, "1")
      process(route.verb.downcase.to_sym, path)
      path.include?("/api/") ? assert_response(401, "#{route.verb} #{path}") : assert_redirected_to(new_session_path, "#{route.verb} #{path}")
    end
  end

  test "HTMseek opens without a login, with Memory and Sources hidden" do
    get collection_path(fixture_collection)
    assert_response :success
    assert_select "#rail-graph"
    assert_select "#rail-collections"
    assert_select "#rail-memory, #rail-sources, #rail-settings, #rail-plugins, #rail-jobs", 0
    sign_in
    get collection_path(fixture_collection)
    assert_select "#rail-memory"
    %w[collections sources settings plugins jobs].each { assert_select "#rail-#{it}[href]" }
    assert_select "#rail-session", 0
  end

  test "the pages that are still being built say so" do
    sign_in
    %w[plugins jobs].each do |name|
      get "/#{name}"
      assert_response :not_implemented
      assert_select "h2", name.capitalize
      assert_select "#rail-#{name}[aria-current=page]"
    end
  end

  test "a visitor may ask only a few questions an hour, an account as many as it likes" do
    ask = -> { post(at("/api/ask"), params: { question: " " }.to_json, headers: { "CONTENT_TYPE" => "application/json" }) }
    5.times { ask.call && assert_response(400) }
    ask.call
    assert_response 429
    sign_in
    ask.call
    assert_response 400
  end

  test "a visitor sees their own questions and the kept ones only" do
    Dir.mktmpdir do |folder|
      pages  = Htmseek::Crew::Pages.new(folder)
      Htmseek::Crew.offices[fixture_collection] = Htmseek::Crew::Office.new("x", "atlas", pages:)
      ids = %w[20260101-120000-aaaaaa 20260101-120001-bbbbbb]
      pages.save({ id: ids[0], question: "Private?", state: "answered" })
      pages.save({ id: ids[1], question: "Kept?", state: "answered", kept: 7 })
      get at("/api/ask/pages")
      assert_equal [ "Kept?" ], response.parsed_body.map { it["question"] }
      get at("/api/ask/pages/#{ids[0]}")
      assert_response 404
      sign_in
      get at("/api/ask/pages")
      assert_equal 2, response.parsed_body.size
    ensure
      Htmseek::Crew.offices.clear
    end
  end

  test "requests that make no sense are refused in words" do
    get at("/api/articles/12345678901234567890")
    assert_response 404
    get at("/api/nothing")
    assert_equal "There is nothing here.", response.parsed_body["error"]
    post at("/api/search"), params: %({"q":"#{"a" * Api::BaseController::LARGEST_BODY}"}), headers: { "CONTENT_TYPE" => "text/plain" }
    assert_response 413
    post at("/api/search"), params: "{nonsense", headers: { "CONTENT_TYPE" => "application/json" }
    assert_response 400
    get "/vendor/..%2F..%2FGemfile"
    assert_response 404
  end

  test "every view gets its data" do
    id = Htmseek::Dataset.for(fixture_collection).articles.first.id
    paths = %w[names status overview graph observatory/charts observatory/meaning search/choices ask/current ask/pages
               knowledge/meta knowledge/graph knowledge/relations knowledge/leads knowledge/matrix]
    [ *paths, "articles/#{id}", "topics/0" ].each { get(at("/api/#{it}")) && assert_response(:success, it) }
    sign_in
    Htmseek::Caretakers.for(fixture_collection).queue.look.finish # else its thread outlives the test
    %w[ask/runs memory/caretakers memory/health memory/closeness memory/life memory/notes memory/proposals].each { get(at("/api/#{it}")) && assert_response(:success, it) }
  end

  test "another site cannot write" do
    ActionController::Base.allow_forgery_protection = true
    post at("/api/search"), params: { q: "x" }.to_json, headers: { "CONTENT_TYPE" => "application/json" }
    assert_response 403
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
