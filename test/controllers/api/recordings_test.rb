require "test_helper"
require_relative "../../support/recording"
require_relative "../../support/recorded_shape"

# Whether the recordings are all there, and no more than that
class RecordingsTest < ActiveSupport::TestCase
  setup { skip "They are being written." if ENV["RECORD"] == "1" }

  test "every route under /c/:collection/api is recorded, with a success" do
    # The last one answers what no other does
    routes   = Rails.application.routes.routes.select { it.path.spec.to_s.start_with?("/c/:collection/api/") && !it.path.spec.to_s.include?("*") && it.defaults[:controller] }.map { [ it.verb, it.defaults.values_at(:controller, :action).join("#") ] }.uniq
    recorded = files.map { JSON.parse(File.read(it)) }.select { it["status"] == 200 }.map { route_of(it["request"]) }
    assert_empty routes - recorded
  end

  test "a test asks for every recording" do
    source = Rails.root.glob("test/{controllers/api,plugins/recorded}/*_recorded_test.rb").sum("") { File.read(it) }
    names  = files.map { it.delete_prefix("#{Recording::FOLDER}/").delete_suffix(".json") }
    # The tests that make names of a part each: folder/part-#{...}
    parts  = source.scan(%r{"([a-z]+/[a-z-]*)\#\{}).flatten.uniq
    lost   = names.reject { |name| source.include?(%("#{name}")) || parts.any? { |part| name.start_with?(part) } }
    assert_empty lost
  end

  private
    def files = Dir[File.join(Recording::FOLDER, "**/*.json")].sort

    # A proposal's id is recorded as <proposal>
    def route_of(request)
      path = RecordedShape.address(request["path"].tr("<>", ""), fixture_collection)
      [ request["method"], Rails.application.routes.recognize_path(path, method: request["method"]).values_at(:controller, :action).join("#") ]
    end
end
