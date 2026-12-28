# frozen_string_literal: true

require_relative "test_helper"

# The parts Htmseek::Crew takes an answer apart into, and the skeptic's table
class CrewAnswerPartsTest < Minitest::Test
  include Htmseek::Crew

  def pool
    @pool ||= Pool.new.tap do |all|
      all.add([ [ 11, 1 ], [ 12, 1 ], [ 21, 2 ] ].map { |id, article_id| Evidence.new(id:, kind: "proposition", status: "extracted", text: "Fact #{id} of 9.", article_id:, title: "On #{article_id}", year: 2020) })
    end
  end

  def citing = @citing ||= Citing.new(pool, [ 1 ])
  def claim(text, number = 1) = citing.claim(text, number)

  # ── blocks and talk ──

  def test_the_type_of_a_line
    assert_equal [ [ "li", "a" ], [ "li", "b" ], [ "h", "c" ], [ "p", "d" ] ], [ "- a", "2. b", "## c", "d" ].map { Block.typed(it) }
  end

  def test_the_lines_of_a_paragraph_are_one
    assert_equal [ [ "p", "a b" ], [ "li", "c" ], [ "p", "d" ], [ "p", "e" ] ], Block.split("a\nb\n- c\nd\n\ne")
    assert_equal [ [ "li", "a" ], [ "li", "b" ] ], Block.joined([ [ "li", "a" ], [ "li", "b" ] ])
  end

  def test_claims_of_a_block_are_changed_or_dropped
    block = Block.new(type: "p", claims: [ claim("One."), claim("Two.") ])

    assert_equal [ "Two." ], block.change { it if it.text == "Two." }.claims.map(&:text)
    assert_predicate block.change { nil }, :empty?
  end

  def test_a_line_without_the_talk_in_it
    assert_equal "- It helps.", Talk.without_talk("- Let me write. It helps.")
    assert_equal "It helps.", Talk.without_talk("It helps.")
  end

  # ── claims and citations ──

  def test_the_marks_of_a_group
    marks = Mark.in("[12, chart 3; #4]")

    assert_equal [ 12, "chart 3", 4 ], marks.map(&:name)
    assert_equal %w[[12] [chart\ 3] [4]], marks.map(&:to_s)
  end

  def test_an_answer_text_becomes_numbered_blocks
    blocks = citing.blocks("One [11]. Two.\n\n**\n\n- Three.")

    assert_equal [ [ "p", [ 1, 2 ] ], [ "li", [ 4 ] ] ], blocks.map { [ it.type, it.claims.map(&:number) ] }
  end

  def test_a_claim_rests_on_a_chart_only_when_it_cites_nothing
    assert_equal [ "Knees lead [chart 1].", [ 1 ] ], claim("Knees lead.").resting_on(1).then { [ it.text, it.charts ] }
    [ "Knees lead [11].", "No memory reports it." ].each { |text| assert_equal claim(text), claim(text).resting_on(1) }
  end

  def test_numbers_beyond_what_is_said
    assert_equal %w[7], claim("It is 7 of 9 [11].").numbers_beyond("nine")
    assert_empty claim("It is 7.").numbers_beyond("nine")
    assert_equal %w[7], citing.strange_numbers(claim("It is 7 of 9 [11]."))
    assert_empty citing.strange_numbers(claim("It is 7 [11][chart 1]."), { 1 => "7 articles" })
  end

  def test_the_quote_of_a_memory_or_of_another_of_its_article
    one = claim("Yes [11][12].").with(quotes: { 12 => "twelve", 21 => "other" })

    assert_equal "twelve", one.quote_of(12) { false }
    assert_equal "other", one.quote_of(11) { it == 21 }
    assert_nil one.quote_of(11) { false }
  end

  def test_a_citing_knows_the_study_before
    assert_equal "In that trial", citing.astray(claim("In that trial it helped [21]."), [ claim("It helps [11]."), claim("So.") ])
    assert_nil citing.astray(claim("In that trial it helped [12]."), [ claim("It helps [11].") ])
    assert_nil citing.astray(claim("In that trial it helped [12]."), [])
  end

  def test_a_judgement_on_a_claim
    one = claim("It is 7 [11].")

    assert_equal [ "partly", "7 is not in what it cites." ], Judgement.new(verdict: "supported").on(one, citing, {}).then { [ it.verdict, it.why ] }
    assert_equal "unsupported", Judgement.new(verdict: "unsupported").on(one, citing, {}).verdict
    assert_equal [ "corrected", "It is 9 [11].", "It is 7 [11]." ],
                 Judgement.new(verdict: "corrected", text: "It is 9 [11].").on(one, citing, {}).then { [ it.verdict, it.text, it.was ] }
  end

  def test_references_are_numbered_by_article
    references = References.new([ claim("A [21]."), claim("B [11][12].") ], pool)

    assert_equal [ [ 21, 11, 12 ], [ 2, 1 ], { 21 => 1, 11 => 2, 12 => 2 } ], [ references.cited_ids, references.article_ids, references.numbers ]
    assert_equal [ 21, 11, 12 ], references.sources.map { it[:id] }
  end

  def test_the_markdown_of_a_block_and_of_a_reference
    text = Markdown.new(Answer.new("A [21]. B [11][12].", pool:), "notes")

    assert_equal "A [1][x]", text.send(:numbered, "A [21][x]")
    assert_equal "- A [1]. **(not checked)**", text.send(:block, Block.new(type: "li", claims: [ claim("A [21].") ]))
    assert_equal "Title. Blood, 2020", text.send(:reference, { title: "Title.", venue: "Blood", year: 2020 })
    assert_equal "Title. 2020. https://garden.example/5", text.send(:reference, { title: "Title", year: 2020, url: "https://garden.example/5" })
    assert_nil text.send(:doubt, claim("A [21].").with(verdict: "supported"))
  end

  # ── the skeptic's table ──

  def test_a_row_of_the_table
    row = Row.of('| who | source 5 | "Forty … in balance" and "sleep" | **yes** |')

    assert_equal [ 1, "source 5", "who", [ "forty", "in balance", "sleep" ] ], [ row.place, row.source, row.text, row.words ]
    assert row.yes? && row.part?
    refute Row.of("a | b").part?
    refute Row.of("a | b | Yes/No").part?
    assert_predicate Row.of("it answers the question | 5 | no"), :about_question?
  end

  def test_where_the_words_of_a_part_are
    passages = Passages.new({ 5 => "Forty children improved.", "chart 1" => "Forty of 9." })

    assert_equal "chart 1", passages.home("chart 1", [ "forty" ])
    assert_equal 5, passages.home("chart 1", [ "forty children" ])
    assert_equal 5, passages.home("both", [ "children improved", "of 9" ])
    assert_nil passages.home("5", [ "fifty" ])
    assert_nil passages.home("5", [])
    refute passages.has?(5, "child")
  end

  def test_a_part_is_proven_by_a_source_and_a_yes
    passages = Passages.new({ 5 => "Forty children improved." })

    assert_predicate Part.of(Row.of('who | 5 | "Forty children" | yes'), passages), :proven?
    refute_predicate Part.of(Row.of('who | 5 | "Forty children" | no'), passages), :proven?
    refute_predicate Part.of(Row.of('who | 5 | "Fifty" | yes'), passages), :proven?
  end

  def test_the_verdict_in_a_text
    assert_equal [ "supported", "unsupported", "unsupported", "partly", nil ],
                 [ "Supported (all)", "not supported", "unsupported", "partly", "fine" ].map { Reading.verdict_in(it) }
  end

  def check(**given) = Check.new(verdict: "supported", why: nil, fixed: nil, quotes: {}, answers: true, loose: false, **given)

  def test_what_a_check_amounts_to
    assert_predicate check, :holds?
    refute_predicate check(answers: false), :holds?
    refute_predicate check(verdict: "partly"), :holds?
    assert_predicate check(verdict: "unsupported", loose: true), :unproven?
    refute_predicate check(loose: true), :unproven?
  end
end
