require "test_helper"
require_relative "../../support/recorded_test"
require_relative "../../support/scripted_crew"

# The Ask view: a question's way through the crew, and the pages it wrote
class AskRecordedTest < RecordedTest
  LEUKEMIA = "Can children with Down syndrome and leukemia do with less chemotherapy?"
  EXERCISE = "Does resistance training make people with Down syndrome stronger?"
  # From an article, from a fact taken from one, and from nowhere
  ANSWER   = <<~TEXT
    Children with myeloid leukemia associated with Down syndrome have superior outcome compared with non-DS patients [3901].

    - Low-dose cytarabine treatment was insufficient to prevent progression to myeloid leukemia [3510].
    - It cures everybody.
  TEXT
  PAGES    = %w[20261230-120000-aaaaaa 20261230-120001-bbbbbb 20261230-120002-cccccc].freeze

  teardown { RobotLab::Audit::Hook.event_log = nil }

  test "a question is answered, with a chart, and everything is checked" do
    Htmseek::Crew.model = ScriptedCrew.model(
      plan: { question: LEUKEMIA, searches: [ "therapy reduction myeloid leukemia", "low-dose cytarabine" ], names: %w[cytarabine], chart: true }, shelve: [ 3901, 3510 ],
      catalogue: { look_up: [ { name: "cytarabine" }, { name: "unobtainium" } ], list_entities: [ { about: "leukemia", type: "chemical" } ] },
      chart: { shows: "articles_by_year", about: "leukemia" }, text: ANSWER
    )
    ask(LEUKEMIA)
    assert_recorded("ask/answered", names: run_name) { by_robot(it) }
    get "/api/ask/pages/#{run_id}"
    assert_recorded("ask/page-answered", names: run_name)
    get "/api/ask/pages"
    assert_recorded("ask/pages-own", names: run_name)
  end

  test "a list is asked for, an answer was kept before, and a follow-up goes with the first question" do
    Htmseek::Crew.model = ScriptedCrew.model(plan: { question: EXERCISE, searches: [ "resistance training" ] },
                                           catalogue: { list_entities: [ { about: "resistance training", type: "disease" } ] })
    ask(EXERCISE)
    assert_recorded("ask/with-kept-answer", names: run_name) { by_robot(it) }
    first = run_name
    travel_to MemoryFixture::NOW + 60
    ask("And what about balance?", after: run_id)
    assert_recorded("ask/follow-up", names: first.transform_values { "<first page>" }.merge(run_name)) { by_robot(it) }
  end

  test "the memory has no answer" do
    Htmseek::Crew.model = ScriptedCrew.model(plan: { question: "Who won the cup?", searches: [ "cup" ] }, text: Htmseek::Crew::Answer::UNKNOWN)
    ask("Who won the cup?")
    assert_recorded("ask/unknown", names: run_name) { by_robot(it) }
  end

  test "what nothing supports is struck out" do
    denies = ->(message) { { text: message.start_with?("Question:") ? "NONE" : "cure | #{message[/^Source (\d+)/, 1]} | | no\nverdict | unsupported\nproblem | Not said" } }
    Htmseek::Crew.model = ScriptedCrew.model(plan: { question: LEUKEMIA, searches: [ "low-dose cytarabine" ] }, shelve: [ 3510 ], text: "Vitamins cure leukemia [3510].", skeptic: denies)
    ask(LEUKEMIA)
    assert_recorded("ask/struck-out", names: run_name) { by_robot(it) }
  end

  test "without the model there are only the texts that a word search finds" do
    Htmseek::Crew.model = CrewFakes::Model.new(gone: "LM Studio does not answer.")
    ask("cytarabine")
    assert_recorded("ask/offline", names: run_name) { by_robot(it) }
  end

  test "a run is followed, is in nobody else's way, and is stopped" do
    Htmseek::Crew.model = CrewFakes::Model.new(planner: ->(_) { { silent: true } })
    run   = crew.ask(LEUKEMIA) { reach }
    names = { run.id => "<page>" }
    get "/api/ask/current"
    assert_recorded("ask/current-of-somebody-else", names:)
    post_json "/api/ask/stop"
    assert_recorded("ask/stop-of-somebody-else", names:)
    post_json "/api/ask", { question: EXERCISE }
    assert_recorded("ask/busy-visitor", names:)
    sign_in
    get "/api/ask/current"
    assert_recorded("ask/current", names:)
    post_json "/api/ask", { question: EXERCISE }
    assert_recorded("ask/busy", names:)
    stopping = stop_when_followed(run)
    post_json "/api/ask/follow"
    stopping.join
    assert_recorded("ask/follow-stopped", names:) { by_robot(it) }
  end

  test "somebody stops their run" do
    Htmseek::Crew.model = CrewFakes::Model.new(planner: ->(_) { { silent: true } })
    sign_in
    crew.ask(LEUKEMIA) { reach }
    post_json "/api/ask/stop"
    assert_recorded "ask/stop"
    50.times { Htmseek::Crew.current ? sleep(0.02) : break }
  end

  recorded "ask/current-none", "/api/ask/current"
  recorded("ask/stop-none") { post_json "/api/ask/stop" }
  recorded("ask/follow-none") { post_json "/api/ask/follow" }
  recorded("ask/no-question") { post_json "/api/ask", { question: " " } }
  recorded("ask/too-long") { post_json "/api/ask", { question: "a" * 501 } }
  recorded("ask/not-json") { post_json "/api/ask", "{nonsense" }
  recorded("ask/too-many") { 6.times { post_json "/api/ask", { question: " " } } }

  recorded "ask/pages-none", "/api/ask/pages"
  recorded("ask/pages-visitor") { write_pages && get("/api/ask/pages") }
  recorded("ask/pages") { write_pages && sign_in && get("/api/ask/pages") }
  recorded("ask/page-kept-visitor") { write_pages && get("/api/ask/pages/#{PAGES[1]}") }
  recorded("ask/page-hidden") { write_pages && get("/api/ask/pages/#{PAGES[0]}") }
  recorded("ask/page-older") { write_pages && sign_in && get("/api/ask/pages/#{PAGES[2]}") }
  recorded("ask/page-none") { sign_in && get("/api/ask/pages/#{PAGES[0]}") }
  recorded("ask/remove") { write_pages && sign_in && delete("/api/ask/pages/#{PAGES[0]}") }
  recorded("ask/remove-none") { sign_in && delete("/api/ask/pages/#{PAGES[0]}") }
  recorded("ask/remove-visitor") { delete "/api/ask/pages/#{PAGES[0]}" }
  recorded("ask/keep-visitor") { post_json "/api/ask/pages/#{PAGES[0]}/keep", { keep: true } }
  recorded("ask/keep-none") { sign_in && post_json("/api/ask/pages/#{PAGES[0]}/keep", { keep: true }) }
  recorded("ask/keep-unchecked") { write_pages && sign_in && post_json("/api/ask/pages/#{PAGES[2]}/keep", { keep: true }) }

  recorded "ask/starters", "/api/ask/starters"

  recorded "ask/runs-visitor", "/api/ask/runs"
  recorded("ask/runs-none") { log && sign_in && get("/api/ask/runs") }
  recorded("ask/runs") { write_pages && write_log && sign_in && get("/api/ask/runs") }

  private
    def ask(question, **more) = FakeModels.new(fixture).during { post_json "/api/ask", { question:, **more } }
    def reach                 = Htmseek::Crew::Reach.whole(data)
    def run_id                = crew.pages.list.first[:id]
    def run_name              = { run_id => "<page>" }

    # Not before: a run that is over is followed by nobody, and the answer says so
    def stop_when_followed(run)
      followed = Queue.new
      run.define_singleton_method(:follow) { |&told| followed.push(true) && super(&told) }
      Thread.new do
        followed.pop(timeout: 10)
        sleep(0.005) until robot_at_work?(run)
        run.stop!
      end
    end

    def robot_at_work?(run)   = run.instance_variable_get(:@robots).any?

    # Three robots work side by side, so only the order of what one of them does means something
    def by_robot(events) = events.group_by { it["data"]["robot"] || "everybody" }.sort.to_h

    def write_pages
      claim = ->(verdict, id) { { text: "It helps [#{id}].", verdict:, cites: [ id ] } }
      PAGES.zip([ {}, { kept: 7 }, { counts: nil } ]).each do |id, more|
        counts = more.key?(:counts) ? {} : { counts: { stated: 1, supported: 1, corrected: 0, partly: 0, unchecked: 0, removed: 0 } }
        crew.pages.save({ id:, question: "Does it help?", asked: "Does it help?", state: "answered", at: "2026-12-30T12:00:00Z", seconds: 9.5, run_id: "run-#{id}",
                                 crew: [ { robot: "writer", state: "done", tokens_in: 7, tokens_out: 3 } ],
                                 answer: { blocks: [ { type: "p", claims: [ claim.call("supported", article("28400376")) ] } ], article_ids: [ article("28400376") ], **counts },
                                 **more.slice(:kept) })
      end
    end

    def log = RobotLab::Audit::Hook.event_log = RobotLab::Audit::EventLog.new(db_path: File.join(@folder, "audit.db"))

    def write_log
      written = log
      at      = { error_class: nil, error_message: nil, started_at: "2026-12-30T12:00:00Z", finished_at: "2026-12-30T12:00:01Z", duration_ms: 1000.4 }
      written.record_network_run(run_id: "run-#{PAGES[0]}", network_name: "atlas_crew", input: '"Does it help?"', result: nil, **at)
      written.record_event(run_id: "run-#{PAGES[0]}", event_type: "robot_run", robot_name: "writer", tool_name: nil, input: nil, output: nil, **at)
      written.record_event(run_id: "run-#{PAGES[0]}", event_type: "tool_call", robot_name: "librarian", tool_name: "search_memory", input: '{"query":"x"}', output: '"Found 2.\nmore"', **at)
      written.record_network_run(run_id: "run-without-page", network_name: "atlas_crew", input: '"And this?"', result: nil, **at, started_at: "2026-12-29T12:00:00Z", error_message: "It broke.")
    end
end

# Keeping an answer writes a memory
class KeepRecordedTest < RecordedTest
  changes_memory

  test "an answer is kept, found among the notes, and let go again" do
    id = "20261230-120000-aaaaaa"
    source = data.articles.first.id
    crew.pages.save({ id:, question: "Does it help?", asked: "Does it help?", state: "answered", at: "2026-12-30T12:00:00Z",
                             answer: { blocks: [ { type: "p", claims: [ { text: "It helps [#{source}].", verdict: "supported", cites: [ source ] } ] } ], article_ids: [ source ],
                                       counts: { stated: 1, supported: 1, corrected: 0, partly: 0, unchecked: 0, removed: 0 } } })
    sign_in
    FakeModels.new(fixture).during { post_json "/api/ask/pages/#{id}/keep", { keep: true } }
    assert_recorded "ask/keep"
    get "/api/memory/notes"
    kept = response.parsed_body["notes"].find { it["page"] == id }
    assert_equal [ "It helps.", "Does it help?", false, [ source ] ], [ *kept.values_at("text", "question", "forgotten"), kept["evidence"].map { it["id"] } ]
    post_json "/api/ask/pages/#{id}/keep", { keep: false }
    assert_recorded "ask/let-go"
  end
end
