require_relative "recording"
require_relative "stable_sorting"
require_relative "fake_models"

# Asks an endpoint what a view asks it, and compares the whole answer with the
# recorded one. RECORD=1 writes the answers down instead.
#
# The memory is the fixture's, and the clock stands still at MemoryFixture::NOW.
class RecordedTest < ActionDispatch::IntegrationTest
  class << self
    # Tests that write to the memory get a fresh one each, and leave none behind
    def changes_memory = @changes = true
    def changes_memory? = @changes == true

    # Defines a test: recorded "overview", "/api/overview"
    def recorded(name, path = nil, **, &)
      test "the answer is as recorded: #{name}" do
        path ? get(path) : instance_exec(&)
        assert_recorded(name, **)
      end
    end

    # The fixture and what was read of it, for all tests that change nothing
    attr_accessor :shared
  end

  setup do
    Htmseek::Dataset.settle
    self.class.changes_memory? || RecordedTest.shared.nil? ? renew : fixture.forget_searches!
    @ours = true
    @before = { pages: Htmseek::Crew.pages }
    use_dataset(RecordedTest.shared)
    Htmseek::Crew.pages = Htmseek::Crew::Pages.new(@folder = Dir.mktmpdir)
    StableSorting.on = true
    travel_to MemoryFixture::NOW
  end

  teardown do
    StableSorting.on = false
    Htmseek::Crew.pages = @before[:pages] if @before
    Htmseek::Crew.model = nil
    forget_everything
    FileUtils.remove_entry(@folder) if @folder
    # Only what setup found to be the fixture's is replaced: what a test wrote is its own
    if @ours && self.class.changes_memory?
      fixture.load!(replace: true)
      RecordedTest.shared = nil
    end
  end

  private
    def fixture = @fixture ||= MemoryFixture.new

    def renew
      fixture.load!
      forget_everything
      RecordedTest.shared = StableSorting.during { travel_to(MemoryFixture::NOW) { Htmseek::Dataset.read } }
    end

    # The application keeps what it read; the memory it read may be gone
    def forget_everything
      Htmseek::Memory.instance_variable_get(:@instances).clear
      Htmseek::Crew.kept = nil
      Htmseek::Health.instance_variable_set(:@report, nil)
      Htmseek::Caretakers.queue.finish
      Htmseek::Caretakers.reset!
      use_dataset(nil)
    end

    def use_dataset(dataset)
      Htmseek::Dataset.instance_variable_set(:@seen, ImportQueue.revision)
      Htmseek::Dataset.instance_variable_set(:@current, dataset)
    end

    def data = Htmseek::Dataset.current

    # @return [Integer] the id of what has the name, so that a request says what it is about
    def entity(name)  = (data.entities.find { it.name == name } || flunk("There is no entity #{name}.")).id
    def article(pmid) = (data.articles.find { it.pmid == pmid } || flunk("There is no article #{pmid}.")).id
    def tag(label)    = (data.tags.find { it.label == label } || flunk("There is no tag #{label}.")).id

    def post_json(path, body = {})
      sent = body.is_a?(String) ? body : JSON.generate(body)
      post path, params: sent, headers: { "CONTENT_TYPE" => "application/json" }
      @sent = body if response.request.post?
    end

    # @return [Hash] what was asked for, so that a recording can be read on its own
    def asked
      { "method" => request.request_method, "path" => request.fullpath, "sent" => (request.post? ? @sent : nil) }.compact.transform_values { it.is_a?(String) ? it.truncate(1100) : it }
    end

    # @param names [Hash] see Recording
    # @yieldparam body [Object] the response, to bring what has no order of its own into one
    def assert_recorded(name, names: {}, &arrange)
      recording = Recording.new(name, names: { HTM.config.actual_database_name => "<database>", **names })
      answer    = { "request" => JSON.parse(JSON.generate(asked)), "status" => response.status, "type" => response.media_type, "body" => body_of(response).then { arrange ? arrange.call(it) : it } }
      return recording.write(answer) && pass if ENV["RECORD"] == "1"

      assert recording.there?, "#{name} was never recorded. See test/recordings/README.md."
      changed = recording.differences(answer)
      assert_empty changed, "#{name} is not as recorded:\n  #{changed.join("\n  ")}\nIf it should have changed, see test/recordings/README.md."
    end

    # The heaviest table comes first, and what a table weighs is not the same everywhere
    def sort_storage(report) = report.merge("storage" => report["storage"].sort_by { it["name"] })

    # A stream becomes the list of its events
    def body_of(response)
      return JSON.parse(response.body) unless response.media_type == "text/event-stream"

      response.body.scan(/^event: (\w+)\ndata: (.*)$/).map { |event, payload| { "event" => event, "data" => JSON.parse(payload) } }
    end
end
