require_relative "recording"
require_relative "recorded_shape"
require_relative "moved_answers"
require_relative "stable_sorting"
require_relative "fake_models"

# Asks an endpoint what a view asks it, and compares the whole answer with the
# recorded one. RECORD=1 writes the answers down instead.
#
# What is asked and answered goes through RecordedShape, as it is called otherwise now.
# The memory is the fixture's, and the clock stands still at MemoryFixture::NOW.
class RecordedTest < ActionDispatch::IntegrationTest
  self.takes_back = false # searches and the crew work in threads of their own, which must see what is written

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
    Htmseek::Dataset.shelves.values.each(&:settle)
    Htmseek::Health.reset! # another test's report has another time
    self.class.changes_memory? || RecordedTest.shared.nil? ? renew : fixture.forget_searches!
    @ours = true
    use_dataset(RecordedTest.shared)
    Htmseek::Crew.offices[collection] = Htmseek::Crew::Office.new(SLUG, collection.answers_namespace, pages: Htmseek::Crew::Pages.new(@folder = Dir.mktmpdir))
    StableSorting.on = true
    travel_to MemoryFixture::NOW
  end

  teardown do
    StableSorting.on = false
    Htmseek::Crew.model = nil
    forget_everything
    FileUtils.remove_entry(@folder) if @folder
    # Only what setup found to be the fixture's is replaced: what a test wrote is its own
    if @ours && self.class.changes_memory?
      fixture.load!(replace: true)
      RecordedTest.shared = nil
    end
  end

  # The addresses as they were, see RecordedShape
  %i[get post delete process].each do |verb|
    define_method(verb) { |*path, **given| super(*path.map { it.is_a?(String) ? RecordedShape.address(it, collection) : it }, **given) }
  end

  private
    SLUG = MemoryFixture::SLUG

    # Asked for anew each time: its revision changes
    def collection = fixture_collection
    def crew       = Htmseek::Crew.for(collection)
    def caretakers = Htmseek::Caretakers.for(collection)

    def fixture = @fixture ||= MemoryFixture.new

    def renew
      fixture.load!
      forget_everything
      RecordedTest.shared = StableSorting.during { travel_to(MemoryFixture::NOW) { Htmseek::Dataset.read(collection.namespace) } }
    end

    # The application keeps what it read; the memory it read may be gone
    def forget_everything
      Htmseek::Memory.instance_variable_get(:@instances).clear
      Htmseek::Health.reset!
      Htmseek::ResultSet::Asking.reset! # what was counted of one memory is not of the next, at the same revision
      Htmseek::Dataset.parts.clear
      Htmseek::Caretakers.offices.values.each { it.queue.finish }
      Htmseek::Caretakers.reset!
      Htmseek::Crew.offices.clear
      Htmseek::Dataset.shelves.values.each(&:settle) # one that still reads would be in the way of the next fixture
      Htmseek::Dataset.shelves.clear
    end

    def use_dataset(dataset) = Htmseek::Dataset.shelves[collection].keep(dataset, collection.revision)

    def data = Htmseek::Dataset.for(collection)

    # @return [Integer] the id of what has the name, so that a request says what it is about
    def entity(name)  = (data.entities.find { it.name == name } || flunk("There is no entity #{name}.")).id
    def article(pmid) = (data.articles.find { it.key == pmid } || flunk("There is no article #{pmid}.")).id
    def tag(label)    = (data.tags.find { it.label == label } || flunk("There is no tag #{label}.")).id

    def post_json(path, body = {})
      sent = body.is_a?(String) ? body : JSON.generate(body)
      post path, params: sent, headers: { "CONTENT_TYPE" => "application/json" }
      @sent = body if response.request.post?
    end

    # @return [Hash] what was asked for, so that a recording can be read on its own
    def asked
      { "method" => request.request_method, "path" => RecordedShape.old_address(request.fullpath), "sent" => (request.post? ? @sent : nil) }.compact.transform_values { it.is_a?(String) ? it.truncate(1100) : it }
    end

    # @param names [Hash] see Recording
    # @param shape [#call] nil: the answer is compared as it is
    # @yieldparam body [Object] the response, to bring what has no order of its own into one
    def assert_recorded(name, names: {}, shape: RecordedShape.method(:old), &arrange)
      recording = Recording.new(name, names: { HTM.config.actual_database_name => "<database>", **names })
      answer    = { "request" => JSON.parse(JSON.generate(asked)), "status" => response.status, "type" => response.media_type, "body" => (shape ? shape.call(body_of(response)) : body_of(response)).then { arrange ? arrange.call(it) : it } }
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
