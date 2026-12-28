# frozen_string_literal: true

require_relative "test_helper"

# What the caretakers are made of. None of it needs the database.
class CaretakersPartsTest < Minitest::Test
  Kinds     = Htmseek::Caretakers::Kinds
  Proposals = Htmseek::Caretakers::Proposals
  Board     = Htmseek::Caretakers::Queue::Board
  Found     = Htmseek::Caretakers::Queue::Found
  Decision  = Htmseek::Caretakers::Rehearsal::Decision

  # ── kinds of cases ──

  def test_why_things_are_together
    { "tag_curator" => [ { similarity: 0.915 }, "Spelled 91% alike" ], "consolidator" => [ { distance: 0.25 }, "75% alike in meaning" ],
      "contradiction_detector" => [ { others: [ 1, 2 ] }, "2 memories close in meaning, but not the same statement" ],
      "archivist" => [ { node_ids: [ 1, 2 ], tag: "a:b" }, "2 memories nobody asked for, all tagged a:b" ],
      "entity_curator" => [ { same_identifier: false, contained: false, similarity: 1 }, "Spelled almost the same" ],
      "profile_keeper" => [ {}, "A new memory about someone who has a profile" ] }.each do |slug, (kase, words)|
      assert_equal words, Kinds.of(slug, kase).why
    end
  end

  def test_the_memories_of_a_case_and_those_that_may_be_retired
    pair, group = Kinds.of("consolidator", { node_id: 1, other_id: nil }), Kinds.of("contradiction_detector", { node_id: 1, others: [ 2 ] })

    assert_equal [ [ 1 ], [ 1 ] ], [ pair.nodes, pair.retirable ]
    assert_equal [ [ 1, 2 ], [] ], [ group.nodes, group.retirable ]
    assert_empty Kinds.of("tag_curator", { a: "x", b: "y" }).nodes
  end

  def test_a_case_with_a_side_missing_is_not_shown
    assert_nil Kinds.of("tag_curator", { similarity: 1 }).shown("k", [ {} ])
    assert_equal [ "k", nil, [ {} ], false ], Kinds.of("profile_keeper", {}).shown("k", [ {} ]).values_at(:key, :alike, :sides, :sure)
  end

  def test_only_the_entity_curator_acts_without_a_robot
    assert_equal %w[entity_curator], Kinds::TEAMS.keys.select { Kinds.named(it).acts_alone? }
  end

  # ── what a decision is called ──

  def account(action, arguments, result, sides) = Htmseek::Caretakers::Words.describe(Decision.new(action:, tool: action.to_s, arguments:, result:), sides)
  def side(id, kind = "entity") = { id:, kind:, name: "name #{id}", text: "text #{id}", facts: [ "Gene", "in 3 articles" ] }

  def test_a_side_is_called_by_its_name_or_by_what_it_says
    found = account(:supersede_node, { reason: "r" }, { superseded: 1, by: 2 }, [ side(1, "proposition"), side(2, "article") ])

    assert_equal [ "Retired: “text 1”", "It is recorded as replaced by: “text 2”" ], found[:changes]
    assert_includes account(:alias_entity, { alias_text: "x" }, { entity: 1 }, [ side(1) ])[:title], "name 1 is also called x"
  end

  def test_an_entity_that_is_no_side_is_the_other_one
    found = account(:merge_entities, {}, { merged: 1, into: 9, rule: :same_identifier }, [ side(1) ])

    assert_equal "Let the other entity stand for name 1", found[:title]
    assert_includes found[:reason], "published authority"
  end

  # ── the memories a decision names ──

  def test_what_an_action_keeps_and_retires
    memories = Htmseek::Caretakers::Bounds::MEMORIES

    assert_equal [ [ 1 ], [ 2, 3 ] ], memories[:merge_nodes].call({ keep_id: "1", drop_ids: "2, 3" })
    assert_equal [ [], [ 0 ] ], memories[:supersede_node].call({})
    assert_equal [ [ 1, 2 ], [] ], memories[:record_conflict].call({ node_ids: "1,2" })
  end

  # ── the board and the list ──

  def test_a_board_drops_cases_and_keeps_distances_when_it_is_cleared
    board = Board.new(%w[a b])
    board["a"] = Found.none("ready").with(cases: { "x" => { n: 1 }, "y" => { n: 2 } })
    board.keep_distances([ 0.5 ])
    board.drop("a") { |_key, kase| kase[:n] == 1 }

    assert_equal [ [ "y", { n: 2 } ] ], board.page("a", 0, 9)
    assert_nil board.case("a", "x")
    assert_nil board.case("none", "x")
    board.clear(%w[a b])
    assert_equal [ 0, [ 0.5 ] ], [ board.status["a"][:waiting], board.distances ]
  end

  def proposal(id, key: "k", state: "open", **facts)
    empty = Proposals::Proposal.members.to_h { [ it, nil ] }
    Proposals::Proposal.new(**empty, id:, key:, state:, words: {}, **facts)
  end

  def test_a_new_proposal_takes_the_place_of_an_open_one_about_the_case
    list = Proposals::List.new
    list.add(proposal("1", state: "applied"))
    list.add(proposal("2"))
    list.add(proposal("3"))

    assert_equal({ "k" => "3" }, list.open_ids)
    assert_equal [ "1" ], list.in_state("applied").map(&:id)
    assert_nil list["2"]
    assert_raises(Proposals::Gone) { list.open!("1") }
  end

  def test_what_is_gone_after_a_change
    gone = ->(action, result, arguments = {}) { proposal("1", decision: Decision.new(action:, tool: "", arguments:, result:), result:).retired }

    assert_equal [ %w[tag_curator], [ "a" ] ], gone.call(:merge_tags, {}, { from: "a" })
    assert_equal [ Proposals::MEMORY_TEAMS, [ 7 ] ], gone.call(:supersede_node, { superseded: 7 })
    assert_equal [ [], [] ], gone.call(:pass, {})
  end

  def test_only_what_was_applied_and_can_be_taken_back_is_undoable
    assert proposal("1", state: "applied", words: { back: true }).undoable?
    refute proposal("1", state: "applied", words: { back: false }).undoable?
    refute proposal("1", words: { back: true }).undoable?
  end
end
