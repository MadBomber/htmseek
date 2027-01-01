require "test_helper"

# The drawer asks for one thing of a kind; the kinds are a list, whatever a route says
class ThingsControllerTest < ActionDispatch::IntegrationTest
  setup { @fern = remember_document("1", title: "Ferns", text: "Ferns like shade.") }
  teardown { Htmseek::Dataset.shelves.clear }

  # A route as a mistake would write it: a kind that the reader happens to answer to
  #
  # Rails gives a controller the helpers of the routes that are there when the first one is loaded. That must not
  # be in here, as no page after it would know an address of the application: so it is loaded before
  def with_route(kind)
    ApplicationController.name
    with_routing do |set|
      set.draw { get "c/:collection/api/things/:id" => "api/things#show", kind:, format: false }
      yield
    end
  end

  test "the kinds are the ones that have a route" do
    assert_equal Api::ThingsController::KINDS, Rails.application.routes.routes.select { it.defaults[:controller] == "api/things" }.map { it.defaults[:kind] }
    assert_predicate Api::ThingsController::KINDS, :frozen?
    get at("/api/articles/#{@fern.id}", @collection)
    assert_equal "Ferns", response.parsed_body["name"]
  end

  test "a kind that is not on the list is not there, though the reader has a method of that name" do
    %w[inspect object_id article].zip([ 404, 404, 200 ]) do |kind, status|
      with_route(kind) { get("/c/#{@collection.slug}/api/things/#{@fern.id}") && assert_response(status, kind) }
    end
    assert_respond_to Htmseek::Reader.new(@collection), :inspect
  end

  test "what was asked for is not said back" do
    with_route("inspect") do
      get "/c/#{@collection.slug}/api/things/1"

      assert_equal "There is nothing here.", response.parsed_body["error"]
    end
  end
end
