# frozen_string_literal: true

require_relative "test_helper"
require_relative "crew_fakes"
require "minitest/mock"

# The parts Htmseek::Crew::Run is made of, and those of the skeptic
class CrewRunPartsTest < Minitest::Test
  include Htmseek::Crew

  def data = @data ||= HtmseekTestRows.dataset

  def brief(question = "Which of these help?", **) = Brief.new(question:, reach: Htmseek::Crew::Reach.whole(data), library: nil, model: nil, **)

  # ── the brief ──

  def test_a_brief_has_an_id_and_a_clock
    one = brief

    assert_match Pages::ID, one.id
    assert_operator one.elapsed, :>=, 0
    assert_nil one.parent_link
    assert_nil one.earlier
    assert_operator one.inspect.size, :<, 80
    assert_raises(ArgumentError) { brief(colour: 1) }
  end

  def test_what_the_planner_is_told
    parent = { id: "p", question: "What?", asked: "What helps?", answer: { blocks: [ { claims: [ { verdict: "supported", text: "It helps [1]." }, { verdict: nil, text: "No." } ] } ] } }
    one    = brief(parent:)

    assert_equal [ 2, "2020 to 2024" ], one.about.values_at(:count, :years)
    assert_equal "Earlier question: What helps?\nIts answer: It helps .", one.earlier
    assert_equal({ id: "p", question: "What?" }, one.parent_link)
  end

  def test_a_plan_is_made_fit_for_use
    plan = brief.plan(question: "Other", searches: [ " a ", "A", "", "b" ], names: %w[x X y z w], chart: true)

    assert_equal({ question: "Which of these help?", searches: %w[a b], names: %w[x y z], chart: true }, plan)
    assert_equal [ "Which of these help?" ], brief.plan(chart: false)[:searches]
  end

  def test_a_question_for_a_number_of_documents_gets_a_chart_as_it_was_understood
    parent = { id: "p", question: "What treats it?" }

    assert brief(parent:).plan(question: "How many documents are about leukemia?", chart: false)[:chart]
    refute brief(parent:).plan(question: "How many children had leukemia?", chart: false)[:chart]
    assert brief(parent:).plan(question: "How many children had leukemia?", chart: true)[:chart]
  end

  def test_a_follow_up_is_understood_with_the_question_before
    parent = { id: "p", question: "What treats it?" }

    assert_equal "What helps children?", brief(parent:).plan(question: "What helps children?", chart: false)[:question]
    assert_equal({ question: "Which of these help? (After: What treats it?)", searches: [ "genes x y" ], names: %w[x y z], chart: false },
                 brief(parent:).plan(question: "which of these help", searches: [ "genes" ], names: %w[x y z], chart: false))
  end

  # ── events ──

  Clock = Data.define(:elapsed)

  def events = @events ||= Events.new(Clock.new(1.5))

  def test_events_are_given_with_their_time_until_the_end
    events.add(:start, { id: 1 })
    events.add(:page, { at: "noon" })
    events.close
    heard = []
    events.follow { |name, payload| heard << [ name, payload ] }

    assert_equal [ [ :start, { at: 1.5, id: 1 } ], [ :page, { at: "noon" } ] ], heard
    assert_predicate events, :closed?
  end

  def test_a_beat_when_nothing_comes
    heard = []
    events.follow(beat: 0.01) { |name, payload| heard << [ name, payload ]; events.close }

    assert_equal [ [ :beat, {} ] ], heard
  end

  def test_the_last_report_of_each_robot_and_the_steps
    [ [ "a", "done", 1 ], [ "b", "working", 2 ], [ "b", "done", 3 ], [ "a", "failed", 4 ] ].each { |robot, state, n| events.add(:robot, { robot:, state:, n: }) }
    events.add(:tool, { tool: "t" })
    events.add(:delta, { text: "x" })

    assert_equal [ 3, 4 ], events.reports.map { it[:n] }
    assert_equal [ [ :tool, { tool: "t" } ] ], events.steps
  end

  # ── the shift ──

  def test_a_shift_knows_who_is_at_work
    shift = Shift.new(Monitor.new)

    assert_equal 7, shift.during(:robot) { shift.any? && 7 }
    refute_predicate shift, :any?
    assert_raises(RuntimeError) { shift.during(:robot) { raise "x" } }
    refute_predicate shift, :any?
  end

  def test_nobody_begins_after_a_stop_or_with_trouble
    shift = Shift.new(Monitor.new)
    refute_predicate shift, :over?
    shift.trouble!(:error)
    assert_equal [ true, false, :error ], [ shift.over?, shift.stopped?, shift.trouble ]
    shift.stop!
    assert_raises(Stopped) { shift.during(:robot) { flunk } }
  end

  # ── the desk ──

  def pool = @pool ||= Pool.new.tap { |all| all.add([ 11, 12, 21 ].map { Evidence.of(it, data) }) }

  def chart(number, by, ids) = Chart.new(number:, by:, shows: "x", title: "T#{number}", caption: "", facts: "F", spec: {}, article_ids: ids)

  def desk(text = nil, charts: [])
    Desk.new(pool:, charts:).tap { it.answer!(text) if text }
  end

  def test_a_desk_without_a_network_shares_nothing
    assert_nil desk.share(:plan, 1)
    assert_nil desk.run_id
    assert_nil desk.judge!
    assert_equal [ "working", [], {} ], [ desk.state, desk.charts, desk.verdicts ]
    assert_operator desk("It helps [11].").inspect.size, :<, 80
  end

  def test_the_charts_that_are_shown
    one = desk("It leads [chart 2].", charts: [ chart(1, "analyst", [ 1 ]), chart(2, "cataloguer", [ 2 ]), chart(3, "cataloguer", [ 3 ]) ])

    assert_equal [ [ 2 ], [ 1, 2 ] ], [ one.cited_charts.map(&:number), one.shown_charts.map(&:number) ]
    assert_equal [ 2 ], one.answer_card[:article_ids]
    assert_equal({ 1 => "T1. F", 2 => "T2. F", 3 => "T3. F" }, one.chart_facts)
  end

  def test_cited_memories_come_first
    assert_equal [ [ 21, true ], [ 11, false ], [ 12, false ] ], desk("It helps [21].").evidence("x").map { it.values_at(:id, :cited) }
  end

  def test_an_answer_that_nothing_is_left_of_says_so
    one = desk("It helps [11].")
    one.verdict!(1, verdict: "unsupported")
    one.judge!
    assert_predicate one.answer, :unknown?

    other = desk("It helps [11].")
    other.unanswered!
    other.judge!
    assert_equal [ Answer::UNKNOWN, "It helps [11]." ], other.answer.claims.map(&:text)
  end

  # ── the course ──

  def test_an_error_is_explained
    course = Course.new(nil, nil, nil)

    assert_equal "The model stopped answering: refused", course.send(:explain, Faraday::ConnectionFailed.new("refused"))
    assert_equal "The crew came to a halt: x", course.send(:explain, RuntimeError.new("x"))
    assert_match "longer context", course.send(:explain, RubyLLM::ContextLengthExceededError.new)
    assert_match "is marked. The crew came to a halt: x", course.send(:unchecked, RuntimeError.new("x"))
  end

  def test_a_word_search_that_fails_is_only_logged
    desk    = Desk.new
    library = Object.new.tap { |one| one.define_singleton_method(:search_words) { |_| raise "down" } }
    run     = Data.define(:library, :question).new(library, "q")
    Course.new(run, desk, nil).send(:offline, "No model")

    assert_equal [ "offline", "No model" ], [ desk.state, desk.message ]
  end

  def test_every_member_waits_for_someone_known
    assert_equal Course::MEMBERS.keys, Course::AFTER.keys
    assert_empty Course::AFTER.values.reject { it == :none }.flatten - Course::MEMBERS.keys
  end

  # ── what the skeptic works with ──

  Answered = Data.define(:answer, :verdicts, :pool, :chart_facts, :asked, :data) do
    def initialize(data: nil, **) = super
    def words = Words.new(Htmseek::Ward::DOMAIN)
  end

  def docket(text, verdicts: {}, facts: {}) = Docket.new(Answered.new(Answer.new(text, pool:, charts: facts.keys), verdicts, pool, facts, "Does it?"))

  def test_the_opening_waits_until_last
    one = docket("One [11]. Two [12]. The memory lacks it: no evidence. No memory says so.", verdicts: { 3 => { verdict: "partly" } })

    assert_equal [ 2, 1 ], one.waiting.map(&:number)
    assert_empty Docket.new(Answered.new(nil, {}, pool, {}, "")).waiting
  end

  def test_when_the_opening_fell
    fell = ->(text, verdict) { docket(text, verdicts: { 1 => { verdict: } }).opening_fell? }

    assert_equal [ false, false, false, true, true ], [ nil, "supported", "corrected", "partly", "unsupported" ].map { fell["One [11].", it] }
    assert fell["The memory does not answer this.", nil]
    refute fell["", nil]
  end

  def test_the_statements_that_held_up_in_their_last_words
    verdicts = { 1 => { verdict: "corrected", text: "Uno [11]." }, 2 => { verdict: "supported" }, 3 => { verdict: "partly" } }

    assert_equal [ "Uno [11].", "Two [12]." ], docket("One [11]. Two [12]. Three [21].", verdicts:).sound
  end

  def test_a_claim_without_citations_is_held_against_all_that_the_answer_cites
    one = docket("One. Two [11][12]. Three [21][chart 1].", facts: { 1 => "T. F" })

    assert_equal [ 11, 21, "chart 1" ], one.sources_of(one.waiting.last).keys # 11 and 12 are of one article
    assert_equal [ 21, "chart 1" ], one.exhibit(one.waiting[1]).sources.keys
  end

  def test_a_hint_for_the_skeptic
    one = docket("It is 77 [11]. In that trial it is so [21].")

    assert_equal "\nNo source has the number 77.\n\n#{one.instance_variable_get(:@run).words.put(Skeptic::ANSWERS, question: 'Does it?')}", one.hint(one.exhibit(one.waiting.last))
    assert_match(/\A\n“In that trial” would be another study/, one.hint(one.exhibit(one.waiting.first)))
  end

  # @return [Docket] of a question that asks how many, with a chart of two drugs
  def counts(text)
    facts = { 1 => "Drugs in articles about leukemia. In the 9 articles about leukemia, all drugs, with the number of articles: cytarabine (8), vitamin C (3)." }
    Docket.new(Answered.new(answer: Answer.new(text, pool:, charts: [ 1 ]), verdicts: {}, pool:, chart_facts: facts, asked: "Which drugs are studied most in people with leukemia?", data:))
  end

  def asked_to_answer?(one) = one.hint(one.exhibit(one.waiting.last)).include?("opens the answer to this question")

  # The model said that "in articles about leukemia" is not "in people with leukemia", and the leader was struck out
  def test_an_opening_that_is_a_count_is_not_asked_whether_it_answers
    refute asked_to_answer?(counts("Cytarabine leads, in 8 of the 9 articles about leukemia [chart 1]."))
    refute asked_to_answer?(counts("There are 9 articles [chart 1]."))
  end

  def test_an_opening_with_something_that_is_not_in_the_chart_is_asked
    assert asked_to_answer?(counts("Cytarabine leads, in 7 of the 9 articles about leukemia [chart 1].")), "a number"
    assert asked_to_answer?(counts("GATA1 leads, in 8 of the 9 articles about leukemia [chart 1].")), "a name"
    assert asked_to_answer?(counts("Cytarabine leads, in 8 articles [chart 1][11].")), "a memory as well"
    assert asked_to_answer?(counts("Cytarabine leads, in 8 articles.")), "no source"
  end

  def claim(text) = Answer.new(text, pool:).claims.first
  def check(**given) = Check.new(verdict: "supported", why: nil, fixed: nil, quotes: { 11 => "cytarabine treats" }, answers: true, loose: false, **given)
  def exhibit(text = "Cytarabine treats leukemia [11].", **) = Exhibit.new(claim: claim(text), sources: { 11 => "Cytarabine treats leukemia. So." }, opening: false, astray: nil, **)

  def test_a_sentence_of_the_source_needs_no_model
    assert_equal({ 11 => "cytarabine treats leukemia" }, exhibit.copied.quotes)
    assert_nil exhibit("Cytarabine cures leukemia [11].").copied
    assert_nil exhibit(opening: true).copied
    assert_nil exhibit(astray: "that trial").copied
  end

  def test_the_messages_to_the_skeptic
    told = nil
    assert_nil exhibit.examined("\nHint") { told = it; "hm" }
    assert_equal "<material>\nSource 11: Cytarabine treats leukemia. So.\n</material>\n\nClaim: Cytarabine treats leukemia.\nHint", told

    same = exhibit(check: check)
    assert_same same, same.reviewed { told = it; "verdict | fine" }
    assert_equal "<material>\nSource 11: Cytarabine treats leukemia. So.\n</material>\n\nSentence: Cytarabine treats leukemia.", told
    assert_equal %w[partly Off], same.reviewed { "verdict | wrong\nproblem | Off" }.check.then { [ it.verdict, it.why ] }
  end

  def test_a_claim_that_names_the_study_before_is_supported_in_part_only
    assert_equal "partly", exhibit(astray: "That trial").judged(check).check.verdict
    assert_equal "unsupported", exhibit(astray: "That trial").judged(check(verdict: "unsupported")).check.verdict
    assert_equal "supported", exhibit.judged(check).check.verdict
    assert_predicate exhibit(opening: true, check: check), :review?
    refute_predicate exhibit(check: check), :review?
  end

  def test_a_correction_is_another_sentence
    fixed = ->(text) { exhibit(check: check(fixed: text)).correction }

    assert_equal "It treats some leukemia", fixed["it treats some leukemia [11]"]
    assert_nil fixed["Too short"]
    assert_nil fixed["cytarabine treats leukemia."]
    assert_nil fixed[nil]
  end

  def test_a_remark_is_no_correction
    fixed = ->(text) { exhibit(check: check(fixed: text)).correction }

    [ "", "—", "— Cytarabine: treats leukemia!", "— (claim matches source: it treats leukemia (some of it), as it says) [11].", "(claim matches source: it treats" ].each { |said| assert_nil fixed[said], said }
    [ "(R)-cytarabine treats some leukemia (n = 12)", "It treats some leukemia (not all)", "No change in leukemia was found" ].each { |said| assert_equal said, fixed[said] }
  end

  # What the skeptic may write on its line "fixed" in place of a sentence. Each was shown as the statement.
  REMARKS = [ "— (claim matches source: it treats leukemia (some (n = 3) of it), as it says)", "(no change: the claim matches the source) (it is supported)",
              "— (claim matches source: p < 0.05) and more)", "— (as its source says: p < 0.05) and all of this is well put)", "— [claim matches source: it treats leukemia, as it says]",
              "1. (claim matches source: it treats leukemia)", "Note (claim matches source: it treats leukemia)", "— claim matches source: it treats leukemia, as it says",
              "The claim is supported as written", "No change needed, the sentence is fine", "Cytarabine treats all leukemia (the claim matches the source)",
              "(it is fine) not applicable to this one", "Nothing to fix in this sentence", "Nothing to correct here at all", "Already correct as it stands", "No correction needed for this one",
              "Leave it as it is, the source says so" ].freeze
  # Sentences with brackets in them, or with words that a remark has too
  CORRECTIONS = [ "(R)-cytarabine treats some leukemia (n = 12)", "(1) Exercise improves strength", "It treats some leukemia (not all)", "Leukemia responds (in 12 of 20 patients)",
                  "It treats some leukemia (95% CI (0.2, 0.4))", "It treats a) some leukemia and b) lymphoma in children", "No change in leukemia was found",
                  "The claim that exercise helps was not tested in this trial", "Note: only 12 of 20 patients responded to treatment", "Note-taking improved recall in older adults",
                  "As stated, the trial enrolled 40 adults", "Claim-based analyses showed lower mortality", "The biosimilar matched the original drug in efficacy",
                  "The consensus statement is supported by three randomized trials", "Mortality was lower (consistent with the original trial)",
                  "The generic was effective (identical to the original formulation)", "The intervention improved a) strength and b) balance.",
                  "Patients received either 1) placebo or 2) cytarabine.", "(R)-cytarabine improved a) strength and 2) balance", "It lowered mortality versus control, p < 0.05)" ].freeze

  def test_a_remark_of_any_shape_is_no_correction
    fixed = ->(text) { exhibit(check: check(fixed: text)).correction }

    REMARKS.each { |said| assert_nil fixed[said], said }
    CORRECTIONS.each { |said| assert_equal said, fixed[said] }
  end

  # The claim's own words with other brackets: a remark, unless the brackets bring a number
  def test_the_claim_with_a_remark_at_its_end_is_no_correction
    fixed = ->(claim, text) { exhibit(claim, check: check(fixed: text)).correction }
    count = "Leukemia was the most common topic (34 articles) [11]."

    [ "(claim matches source)", "(as its source says)", "(claim matches source: p < 0.05)" ].each { |said| assert_nil fixed["Exercise under study improves strength [21].", "Exercise under study improves strength #{said}"], said }
    assert_nil fixed[count, "Leukemia was the most common topic (34 articles, as the chart says)"]
    assert_nil fixed["Leukemia (in adults) responds [11].", "Leukemia responds (in children)"]
    # A number that the claim has not is what the skeptic puts right; whether a source has it is checked afterwards
    assert_equal "Leukemia was the most common topic (31 articles)", fixed[count, "Leukemia was the most common topic (31 articles)"]
    assert_equal "Mortality fell (HR 0.86, 95% CI 0.72–1.02)", fixed["Mortality fell (HR 0.72, 95% CI 0.60–0.86) [11].", "Mortality fell (HR 0.86, 95% CI 0.72–1.02)"]
    assert_equal "Exercise under study improves strength (n = 12)", fixed["Exercise under study improves strength [21].", "Exercise under study improves strength (n = 12)"]
    assert_equal "Leukemia responds (in 12 of 20 patients)", fixed["Leukemia (in adults) responds [11].", "Leukemia responds (in 12 of 20 patients)"]
  end

  def test_the_parts_of_a_remark
    parts = ->(words) { Remark.new(words:).then { [ it.outside, *it.groups ].map { |part| part.squeeze(" ").strip } } }

    assert_equal [ "It treats leukemia" ], parts["It treats leukemia"]
    assert_equal [ "-cytarabine treats", "R", "n = 12 a b" ], parts["(R)-cytarabine treats (n = 12 [a {b}])"]
    assert_equal [ "— it", "is not closed" ], parts["— it (is not closed"]
    assert_equal [ "more", "one", "— and" ], parts["— (one) and) more"]
    assert_equal [ "It helps a strength and 2 balance, p < 0.05" ], parts["It helps a) strength and 2) balance, p < 0.05)"]
    assert_equal [ "-drug helps a strength", "R" ], parts["(R)-drug helps a) strength"]
    assert_equal [ "", "R", "-drug helps, p < 0.05" ], parts["(R)-drug helps, p < 0.05)"]
    assert_equal [ "", "full width" ], parts["（full width）"]
  end

  def test_a_remark_that_repeats_the_claim_or_agrees_with_it
    claim = "Exercise helps older adults"
    [ "Yes, exercise helps older adults", "The source says exactly this, so nothing to fix", "This is already correct per the source text",
      "Verified against source 21: wording is accurate and complete", "Exercise helps older adults, as the source says", "【the claim matches the source】 as it is written" ].each do |said|
      assert Remark.new(words: said).instead_of?(claim), said
    end
    [ "Exercise helps most older adults", "The source says that exercise helps some older adults", "Right-handed adults are helped by exercise",
      "Exercise helps 31 of 40 older adults, as the source says", "Source code of older programs helps nobody" ].each do |said|
      refute Remark.new(words: said).instead_of?(claim), said
    end
  end

  # Sentences that open with what it writes when it has nothing to say
  def test_a_sentence_that_opens_like_nothing_is_a_correction
    fixed = ->(text) { exhibit(check: Check.read("a | 11 | | no\nverdict | partly\nfixed | #{text}", { 11 => "So." })).correction }

    [ "No change in strength was found after 12 weeks", "None of the 113 patients improved", "Nothing improved in the control group", "No changes were seen in 12 of 20 patients",
      "Same-day discharge was safe in children", "Unchanged BMI was seen in all groups" ].each { |said| assert_equal said, fixed[said] }
    [ "None", "none — it matches the source exactly", "No change needed here at all", "no changes: it is fine as it stands", "Nothing to add to this claim", "Nothing wrong with this claim",
      "Unchanged from the claim as written", "N/A since the claim is right", "No problem with this claim at all", "Same as the claim above", "(none) it is all fine" ].each { |said| assert_nil fixed[said], said }
  end

  def test_a_bracket_too_many_at_the_end_is_a_slip_when_the_line_began_with_a_word
    fixed = ->(text) { exhibit(check: check(fixed: text)).correction }

    assert_equal "Drug (10 mg) lowered mortality, p < 0.05)", fixed["Drug (10 mg) lowered mortality, p < 0.05)"]
    assert_nil fixed["— (10 mg) and all of this is well put)"]
  end

  # Other brackets in the place of the claim's: a correction when the source has these words, one after the other
  def test_the_claim_with_words_of_the_source_in_its_brackets_is_a_correction
    fixed = ->(text, source) { exhibit("Strength improved (in adults) [11].", check: check(fixed: text)).with(sources: { 11 => source }).correction }

    assert_equal "Strength improved (in children)", fixed["Strength improved (in children)", "Strength improved in children."]
    assert_nil fixed["Strength improved (in children)", "Strength improved in older people."]
    assert_nil fixed["Strength improved (verbatim)", "Strength improved in adults."]
    assert_nil fixed["Strength improved (in adults)", "Strength improved in adults."]
    assert_nil fixed["Strength improved (in adults) (in children)", "Strength improved in children."]
  end

  # Counted, and not timed: no pattern goes back over what it read, and the brackets are read once
  def test_a_remark_of_any_length_is_read_once
    long = [ "(" * 20_000, "(a" * 10_000, "#{'(a' * 6_000}#{')' * 8_000}", "(x) #{'and more) ' * 2_000}", "(the claim matches) #{'a) ' * 6_667}", "so the claim matches " * 1_000, "no change needed " * 1_200, "— (#{'(n = 3) ' * 2_600})", "[1#{',1' * 9_999}" ]

    assert_equal [ true ] * 4, [ Remark::OPENS, Remark::SPOKEN, Remark::SOURCED, Reading::EMPTY ].map { Regexp.linear_time?(it) }
    long.each { |said| assert_operator said.size, :>=, 20_000 }
    long.each { |said| assert_nil exhibit(check: check(fixed: said)).correction, said[0, 20] }
    assert_equal 20_000, Remark.new(words: "(a" * 10_000).groups.sum(&:size)
  end

  def test_a_strict_reader_with_nothing_to_put_in_its_place
    said = "verdict | wrong\nproblem | Off\nfixed | no change needed, the sentence is fine"
    one  = exhibit(opening: true, check:).reviewed { said }

    assert_equal [ "partly", "Off", nil ], one.check.to_h.values_at(:verdict, :why, :fixed)
    assert_nil one.correction
    assert_nil one.rival(Answer.new("Cytarabine treats leukemia [11].", pool:))
    assert_nil exhibit(opening: true, check: check(fixed: "No change needed, the sentence is fine")).correction
  end

  # ── pages as they are stored ──

  Shelf = Struct.new(:gone) do
    def let_go(node) = self.gone = node
  end

  # A page from before the verdicts counted is read without them, see Pages#find. Keeping must not write that.
  def test_keeping_or_letting_go_changes_nothing_else_in_the_file
    Dir.mktmpdir do |folder|
      pages  = Pages.new(folder)
      id     = "20261228-101500-abcdef"
      office = Office.new("x", "atlas", pages:, kept: shelf = Shelf.new)
      pages.save({ id:, state: "answered", kept: 7, markdown: "It helps.", answer: { blocks: [ { type: "p", claims: [ { text: "It helps [1].", verdict: "supported", was: nil, why: nil } ] } ], removed: [] } })
      before = File.read(File.join(folder, "#{id}.json"))

      assert_equal [ nil, nil ], pages.find(id).then { [ it[:markdown], it.dig(:answer, :blocks, 0, :claims, 0, :verdict) ] }
      assert_nil office.keep(pages.find(id), keep: false)[:kept]
      assert_equal [ 7, before.sub('"kept":7', '"kept":null') ], [ shelf.gone, File.read(File.join(folder, "#{id}.json")) ]
      assert_equal [ "#{id}.json" ], Dir.children(folder)
    end
  end

  def test_a_note_on_a_stored_page
    Dir.mktmpdir do |folder|
      pages = Pages.new(folder)
      pages.save({ id: "20261228-101500-abcdef", question: "Why?" })

      assert_equal({ id: "20261228-101500-abcdef", question: "Why?", kept: 3 }, pages.note("20261228-101500-abcdef", kept: 3))
      assert_equal 3, pages.find("20261228-101500-abcdef")[:kept]
      assert_nil pages.note("20261228-101500-000000", kept: 3)
      assert_nil pages.note("no id", kept: 3)
    end
  end

  def test_the_rival_of_a_claim_has_its_number_and_no_check
    answer = Answer.new("Cytarabine treats leukemia [11].", pool:)
    one    = exhibit(check: check(fixed: "It treats some leukemia", why: "Too much"))
    rival  = one.rival(answer)

    assert_equal [ "It treats some leukemia [11].", 1, nil ], [ rival.claim.text, rival.claim.number, rival.check ]
    assert_equal({ verdict: "corrected", why: "Too much", quotes: { 11 => "cytarabine treats" }, text: "It treats some leukemia [11]." }, one.put_right(check))
    assert_nil exhibit("Cytarabine treats it.", check: check(fixed: "It treats some leukemia")).rival(answer)
  end

  def test_what_a_statement_keeps_silent_about_needs_words_of_a_source
    read = ->(reply) { Outcome.read(reply, { 11 => "Forty took part. Balance improved (P < 0.01)." })&.full }

    assert_equal "Forty were tested and balance improved", read.("**found** | \"Balance improved\"\n**full:** Forty were tested and balance improved")
    assert_equal "Forty had better balance.", read.("claims | forty\nfound | \"Balance improved\" |\ntold | no\nfull | \"Forty had better balance.\" |")
    [ "found | none\nfull | Forty were tested", "found | \"Balance got worse\"\nfull | It got worse", "found | \"Balance improved\"", "found | \"Balance improved\"\nfull | none",
      "found |\nfull | Forty were tested", "found | \"Balance improved\"\ntold | Yes\nfull | Balance improved", "I see no result.", "" ].each { assert_nil read.(it), it }
  end

  def test_what_the_statements_tell
    claims = Answer.new("It was **tested** [11]. It helps [11]. It was measured [11]. It is known [11].", pool:).claims

    assert_equal "1. It was tested.\n2. It helps.\n3. It was measured.\n4. It is known.", Outcome.list(claims)
    assert_equal({ 1 => :open, 2 => :result, 3 => :open }, Outcome.kinds("1 | open\n2 | result\n**3.** | Open\n3 | result\n4 | known\n0 | open\n9 | open", claims))
    assert_empty Outcome.kinds("All of them are fine.", claims)
  end

  def test_a_completed_claim_goes_the_way_of_a_correction
    one = exhibit.completed("Cytarabine treats leukemia, and all were cured", "Half")

    assert_equal [ "Cytarabine treats leukemia, and all were cured", "Half" ], [ one.correction, one.put_right(check)[:why] ]
  end

  def test_a_result_has_to_stay_in_the_longer_sentence
    skeptic = Skeptic.new(:skeptic, nil, nil)
    full    = ->(kind) { skeptic.instance_variable_set(:@kinds, { 1 => kind }) && skeptic.send(:fuller, exhibit, "All children were cured")&.correction }

    assert_equal [ "All children were cured", nil ], [ full[:open], full[:result] ]
    assert_nil skeptic.send(:fuller, exhibit, nil)
  end


  def test_a_number_that_no_source_has
    one = docket("It is 77 [11]. It is so [21].")

    assert_equal [ true, false ], one.waiting.sort_by(&:number).map { one.strange?(it) }
  end

  def test_the_verdict_on_a_claim_that_holds
    assert_equal "supported", exhibit(check: check).acceptance[:verdict]
    assert_equal [ "corrected", "Cytarabine treats leukemia [11]." ], exhibit("Cytarabine treats leukemia.", check: check).acceptance.values_at(:verdict, :text)
    assert_equal Exhibit::BASELESS, exhibit("Format: bullets.", check: check).acceptance
  end

  def test_the_verdict_on_a_claim_that_does_not_hold
    partly = check(verdict: "partly", why: "Half")

    assert_equal({ verdict: "partly", why: "Half" }, exhibit(check: partly).refusal)
    assert_equal "unsupported", exhibit("Cytarabine treats it.", check: partly).refusal[:verdict]
    assert_equal({ verdict: "unsupported", why: "It is true, but it does not answer the question." }, exhibit(opening: true, check: check(answers: false)).refusal)
  end

  # ── a member ──

  def member(kind = Writer, **answers)
    run = Object.new.tap { |one| answers.each { |name, answer| one.define_singleton_method(name) { |*, **| answer } } }
    kind.new(:writer, run, nil)
  end

  def test_tokens_add_up
    robot = Data.define(:tokens).new(CrewFakes::Tokens.new(input: 3, output: nil))
    one   = member
    2.times { one.send(:count, robot) }

    assert_equal [ 6, 0 ], one.instance_variable_get(:@tokens)
    assert_equal 0, one.send(:seconds, nil)
  end

  def test_a_member_does_not_go_on_after_a_stop
    assert_raises(Stopped) { member(stopped?: true).send(:go_on!) }
    assert_nil member(stopped?: false).send(:go_on!)
  end

  def test_the_writer_answers_from_counts_only_when_there_are_some
    assert member(plan: { chart: true }, charts: [ 1 ]).send(:counted?)
    refute member(plan: { chart: true }, charts: []).send(:counted?)
    refute member(plan: { chart: false }, charts: [ 1 ]).send(:counted?)
  end

  def test_the_nearest_articles_whole
    article = Evidence.of(2, data)
    one     = member(pool: pool.tap { it.add([ article ]) }, reach: Htmseek::Crew::Reach.whole(data))

    assert_equal [ [ 1, "article" ], [ 2, "article" ] ], one.send(:whole_articles).map { [ it.id, it.kind ] }.sort
  end
end

# The rest of what Htmseek::Crew does in parts: its door, the log, the model and the pages
class CrewDoorPartsTest < Minitest::Test
  Crew = Htmseek::Crew

  def test_a_question_is_trimmed_before_it_is_asked
    assert_equal "a b", Crew.askable("  a   b\n")
    assert_raises(Crew::Refused) { Crew.askable(nil) }
    assert_raises(Crew::Refused) { Crew.askable("a" * 501) }
  end

  def test_letting_go_of_a_page_that_was_not_kept_changes_nothing
    page = { id: "p" }

    assert_nil Crew::Office.new("x", "atlas").send(:let_go, page)
    assert_equal({ id: "p" }, page)
  end

  def test_what_a_tool_said
    assert_equal "Done", Crew::RunLog.result('#<data RubyLLM::Tool::Halt content="Done">')
    assert_equal "plain", Crew::RunLog.result('"plain"')
    assert_equal "", Crew::RunLog.result(nil)
  end

  def test_an_entry_of_the_log
    run   = { run_id: "r", input: '"Why?"', duration_ms: 1.6 }
    entry = Crew::RunLog.entry(run, nil, [ { event_type: "robot_run", robot_name: "writer" }, { event_type: "tool_call", robot_name: "writer", output: "x" } ])

    assert_equal [ "r", nil, "Why?", 2, 1, 1 ], [ *entry.values_at(:run_id, :page, :question, :ms), entry[:robots].size, entry[:tools].size ]
  end

  def test_the_limits_of_a_robot
    assert_equal({ rounds: 4, max_tokens: 9, temperature: 0.2 }, Crew::Model::Limits.new(max_tokens: 9).to_h)
    assert_raises(ArgumentError) { Crew::Model::Limits.new(tokens: 9) }
  end

  def test_an_answer_with_no_verdict_on_any_claim
    answer = { blocks: [ { claims: [ { verdict: "supported" }, { verdict: "partly" } ] } ], removed: [ 1 ] }

    assert_equal({ stated: 2, supported: 0, corrected: 0, partly: 0, unchecked: 2, removed: 1 }, Crew::Pages.unchecked(answer)[:counts])
  end

  def test_what_goes_with_a_kept_answer
    page = { id: "p", asked: "Why?", answer: { article_ids: [ 1 ], counts: { stated: 2, removed: 0 } } }
    data = Crew::Kept.new("atlas").send(:metadata, page, [ { cites: [ 5, 5 ] } ])

    assert_equal [ "Why?", "p", [ 1 ], [ 5 ] ], data.values_at("question", "page", "article_ids", "memory_ids")
    assert_match "These 1 of its 2 statements", data["reasoning"]
  end
end
