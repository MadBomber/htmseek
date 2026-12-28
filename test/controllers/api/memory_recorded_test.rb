require "test_helper"
require_relative "../../support/recorded_test"

# What the caretakers' robots are asked, and answer, without a model
module CaretakersAtWork
  # Says something, then calls the tools it is told to
  Robot = Data.define(:team, :calls, :tell) do
    def run(_brief, **)
      tools = Htmseek::Caretakers.tools(team).to_h { [ it.name.split("--").last, it ] }
      calls.each do |name, arguments|
        tell.call(:text, { text: "This is what I would do." })
        tell.call(:tool, { name:, arguments: })
        tools.fetch(name).call(**arguments)
      end
    end
  end

  private
    # Lets one team look, and its robots do as the script says
    #
    # @param script [Proc] gets the case, gives [[tool, arguments]]
    # @return [Array(String, Hash)] key and case of the first one that needs a robot
    def at_work(slug, needs_robot: true, &script)
      settings = Htmseek::Caretakers.settings
      team     = HTM::Robots.team_classes.fetch(slug).new(settings:)
      queue    = Htmseek::Caretakers::Queue.new({ slug => team }, namespace: collection.namespace).look.finish
      found    = collection.within { queue.page(slug, 0, 500).find { |_key, kase| team.needs_robot?(kase) == needs_robot } }
      robots   = ->(asked, **, &tell) { Robot.new(asked, script.call(asked.kase), tell) }
      open_office(queue, proposals: Htmseek::Caretakers::Proposals.new(queue:, settings:, robots:))
      found
    end

    def open_office(queue, **) = Htmseek::Caretakers.offices[collection] = Htmseek::Caretakers::Office.new(collection.namespace, queue:, **)

    def ask(slug, key) = post_json("/api/memory/ask", { team: slug, case: key })

    # @return [Hash] see Recording: a proposal's id is made by chance
    def proposal_name = proposal_id ? { proposal_id => "<proposal>" } : {}
    def proposal_id   = %w[open applied].flat_map { caretakers.proposals.list(it) }.first&.fetch(:id)
end

# The Memory view as it is opened
class MemoryRecordedTest < RecordedTest
  include CaretakersAtWork

  NOTHING = 999_999_999

  # Everything here is for who has an account
  { get: %w[caretakers proposals health closeness life notes cases/tag_curator], post: %w[look ask proposals/1/apply proposals/1/dismiss proposals/1/undo notes/1/forget notes/1/restore] }.each do |verb, paths|
    paths.each do |path|
      test "a visitor may not #{verb} #{path}" do
        process(verb, "/api/memory/#{path}")
        assert_recorded "memory/visitor-#{path.tr("/", "-")}"
      end
    end
  end

  recorded("memory/caretakers-looking") { sign_in && before_looking { get "/api/memory/caretakers" } }
  recorded("memory/look") { sign_in && before_looking { post_json "/api/memory/look" } }
  recorded("memory/closeness-looking") { sign_in && before_looking { get "/api/memory/closeness" } }
  recorded("memory/caretakers") { looked && get("/api/memory/caretakers") }
  recorded("memory/closeness") { looked && get("/api/memory/closeness") }
  HTM::Robots.team_classes.each_key do |slug|
    recorded("memory/cases-#{slug}") { looked && get("/api/memory/cases/#{slug}?offset=0&limit=6") }
  end
  recorded("memory/cases-more") { looked && get("/api/memory/cases/entity_curator?offset=6&limit=12") }
  recorded("memory/cases-beyond") { looked && get("/api/memory/cases/entity_curator?offset=5000&limit=12") }
  recorded("memory/cases-no-team") { looked && get("/api/memory/cases/nobody?offset=0&limit=6") }


  test "how healthy the memory is" do
    sign_in
    { "health" => "", "health-again" => "?again=1" }.each do |name, query|
      get "/api/memory/health#{query}"
      assert_recorded("memory/#{name}") { sort_storage(it) }
    end
  end

  recorded("memory/life") { sign_in && get("/api/memory/life") }
  recorded("memory/notes") { sign_in && get("/api/memory/notes") }
  recorded("memory/proposals-none") { sign_in && get("/api/memory/proposals") }
  recorded("memory/note-none") { sign_in && post_json("/api/memory/notes/#{NOTHING}/forget") }
  recorded("memory/note-of-the-articles") { sign_in && post_json("/api/memory/notes/#{data.articles.first.id}/forget") }
  %w[apply dismiss undo].each do |change|
    recorded("memory/#{change}-none") { sign_in && post_json("/api/memory/proposals/nothing/#{change}") }
  end

  recorded("memory/ask-no-team") { sign_in && post_json("/api/memory/ask", { team: "nobody", case: "x" }) }
  recorded("memory/ask-no-case") { sign_in && at_work("tag_curator") { [] } && ask("tag_curator", "nothing") }

  test "a robot decides nothing" do
    sign_in
    key, = at_work("tag_curator") { [] }
    ask "tag_curator", key
    assert_recorded "memory/ask-undecided"
  end

  test "a proposal is made, listed, shown with its case, and dismissed" do
    sign_in
    key, = at_work("tag_curator") { [ [ "merge_tags", { from: it[:a], into: it[:b] } ] ] }
    ask "tag_curator", key
    names = proposal_name
    assert_recorded("memory/ask", names:)
    get "/api/memory/proposals"
    assert_recorded("memory/proposals-open", names:)
    get "/api/memory/cases/tag_curator?offset=0&limit=6"
    assert_recorded("memory/cases-with-proposal", names:)
    post_json "/api/memory/proposals/#{proposal_id}/dismiss"
    assert_recorded("memory/dismiss", names:)
  end

  private
    # Looking takes the caretakers a second, and it changes nothing: once for all tests here
    def looked
      open_office(@@queue ||= caretakers.queue.look.finish)
      sign_in
    end

    # As the page finds it when nobody has looked yet
    def before_looking(&)
      queue = caretakers.queue
      queue.stub(:look, queue, &)
    end
end

# What is applied changes the memory
class MemoryChangesRecordedTest < RecordedTest
  include CaretakersAtWork
  changes_memory

  setup { sign_in }

  test "tags are merged, which cannot be undone" do
    key, = at_work("tag_curator") { [ [ "merge_tags", { from: it[:a], into: it[:b] } ] ] }
    ask "tag_curator", key
    names = proposal_name
    post_json "/api/memory/proposals/#{proposal_id}/apply"
    assert_recorded("memory/apply-tags", names:)
    get "/api/memory/proposals"
    assert_recorded("memory/proposals-applied", names:)
    post_json "/api/memory/proposals/#{proposal_id}/undo"
    assert_recorded("memory/undo-tags", names:)
  end

  test "entities are merged and taken apart again" do
    key, = at_work("entity_curator") { [ [ "merge_entities", { from_id: it[:a], into_id: it[:b] } ] ] }
    ask "entity_curator", key
    names = proposal_name
    assert_recorded("memory/ask-entities", names:)
    id = proposal_id
    post_json "/api/memory/proposals/#{id}/apply"
    assert_recorded("memory/apply-entities", names:)
    post_json "/api/memory/proposals/#{id}/undo"
    assert_recorded("memory/undo-entities", names:)
  end

  test "what has changed since the robot looked is not applied" do
    key, kase = at_work("tag_curator") { [ [ "merge_tags", { from: it[:a], into: it[:b] } ] ] }
    ask "tag_curator", key
    names = proposal_name
    HTM.db[:tags].where(name: kase[:a]).delete
    post_json "/api/memory/proposals/#{proposal_id}/apply"
    assert_recorded("memory/apply-changed", names:)
  end

  test "a note is forgotten and restored" do
    note = HTM.db[:nodes].where(namespace: collection.answers_namespace, deleted_at: nil).min(:id)
    post_json "/api/memory/notes/#{note}/forget"
    assert_recorded "memory/forget"
    get "/api/memory/notes"
    assert_recorded "memory/notes-forgotten"
    post_json "/api/memory/notes/#{note}/restore"
    assert_recorded "memory/restore"
  end
end
