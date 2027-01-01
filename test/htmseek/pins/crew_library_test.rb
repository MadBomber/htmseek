# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Htmseek::Crew::Library and Kept, with an HTM that only answers
class CrewLibraryPinTest < Minitest::Test
  include PinWorld

  Library = Htmseek::Crew::Library
  Kept    = Htmseek::Crew::Kept

  def data
    @data ||= PinWorld.dataset(articles: [ 1 ], propositions: [ 11, 12 ], links: { 11 => 1, 12 => 1 },
                               entities: [ entity(1, "leukemia"), entity(2, "GATA1", "gene") ], mentions: { 11 => [ 1 ], 12 => [ 1, 2 ] }, tags: [ tag(1, "a:balance-training") ])
  end

  def reach = Htmseek::Crew::Reach.whole(data)

  # Memory.with gives +htm+ for the time of the block
  def with_htm(htm, &) = Htmseek::Memory.stub(:with, ->(*, **, &block) { block.call(htm) }, &)

  class Store
    def initialize = @x = nil
  end

  def htm(rows, asked: [])
    store = Store.new
    Object.new.tap do |one|
      one.define_singleton_method(:long_term_memory) { store }
      one.define_singleton_method(:recall) { |query, **options| (asked << [ query, options ]) && rows }
    end
  end

  def test_search_drops_what_is_only_the_least_unrelated
    asked = []
    rows  = [ { "id" => 11, "similarity" => 0.62 }, { "id" => 12, "similarity" => 0.61, "text_rank" => 0.29 }, { "id" => 1, "text_rank" => 0.3 }, { "id" => 99, "similarity" => 1 } ]

    found = with_htm(htm(rows, asked:)) { Library.new(Htmseek::Crew::Reach.whole(data), kept: nil).search("balance") }

    assert_equal [ 11, 1 ], found.map(&:id)
    assert_equal [ [ "balance", { raw: true, node_ids: nil, strategy: :hybrid, limit: 10 } ] ], asked
  end

  def test_a_word_search_keeps_all_and_the_status_htm_gives
    found = with_htm(htm([ { "id" => 11, "epistemic_status" => "observed" } ])) { Library.new(Htmseek::Crew::Reach.whole(data), kept: nil).search_words("x") }

    assert_equal [ "observed" ], found.map(&:status)
  end

  def test_tags_named_in_the_question_stand_for_the_model
    store = Store.new
    holder = Data.define(:long_term_memory).new(store)
    Library.name_tags(holder, data)

    assert_equal({ extracted: [], matched: [ "a:balance-training" ] }, store.query_tag_matches("Does training help balance?"))
    assert_empty store.query_tag_matches("Does balance help?")[:matched]
    Library.name_tags(holder, nil)
    assert_empty store.query_tag_matches("balance training")[:matched]
  end

  def test_an_entity_with_the_memories_closest_to_the_question
    found = with_htm(htm([])) { Library.new(Htmseek::Crew::Reach.whole(data), kept: nil).entity("Leukemia", about: "x", limit: 1) }

    assert_equal [ "leukemia", 1, [ "GATA1" ], [ 12 ] ], [ found[:entity].name, found[:articles], found[:related], found[:evidence].map(&:id) ]
    assert_nil Library.new(Htmseek::Crew::Reach.whole(data), kept: nil).entity("nobody", about: "x")
  end

  def test_memories_that_are_gone_are_left_out_and_kept_answers_are_asked_for
    kept    = Object.new.tap { |one| one.define_singleton_method(:recall) { |question, **| [ "about #{question}" ] } }
    library = Library.new(Htmseek::Crew::Reach.whole(data), kept:)

    assert_equal [ 1 ], library.memories([ 1, 99 ]).map(&:id)
    assert_equal [ "about q" ], library.kept("q")
    assert_equal "#<Htmseek::Crew::Library>", library.inspect
  end

  # ── kept answers ──

  def kept_with(durable)
    Kept.new("atlas").tap { |kept| kept.define_singleton_method(:adapter) { |&block| block.call(durable) } }
  end

  def page
    claims = [ { verdict: "supported", text: "**It helps** [11] .", cites: [ 11 ] }, { verdict: "partly", text: "No.", cites: [ 12 ] },
              { verdict: "corrected", text: "It lasts [11][1].", cites: [ 11, 1 ] } ]
    { id: "p1", asked: "Does it?", answer: { counts: { supported: 1, corrected: 1, stated: 3, removed: 1 }, article_ids: [ 1 ], blocks: [ { claims: } ] } }
  end

  def test_keeping_remembers_only_what_held_up
    remembered = nil
    htm        = Object.new.tap { |one| one.define_singleton_method(:remember) { |content, **options| (remembered = [ content, options ]) && 7 } }

    assert_equal 7, kept_with(Data.define(:htm).new(htm)).keep(page)
    content, options = remembered
    assert_equal "Does it?\n\nIt helps.\nIt lasts.", content
    assert_equal [ :inferred, 0.5 ], options.values_at(:status, :confidence)
    assert_equal [ "atlas_crew", "fact", "Does it?", "p1", [ 1 ], [ 11, 1 ] ], options[:metadata].values_at("source", "category", "question", "page", "article_ids", "memory_ids")
    assert_equal "The crew wrote this from 1 article. These 2 of its 4 statements were checked against their sources and supported; the others are left out.",
                 options[:metadata]["reasoning"]
  end

  def test_recall_gives_at_most_two_that_share_half_of_the_words
    entry   = Data.define(:node_id, :content)
    entries = [ entry.new(1, "knee pain\n\nYes."), entry.new(2, "other"), entry.new(3, "knee pain alone"), entry.new(4, "knee pain\n\nNo.") ]
    durable = Object.new.tap { |one| one.define_singleton_method(:recall) { |**| entries } }
    node    = Data.define(:metadata).new({ "page" => "p", "memory_ids" => [ 5 ] })
    HTM::Jobs::Runner.connect!

    found = HTM::Models::Node.stub(:with_ids, [ node ]) { kept_with(durable).recall("knee pain", reach:) }

    assert_equal [ 1, 3 ], found.map(&:id)
    assert_equal [ "knee pain", "Yes.", "p" ], found.first.to_h.values_at(:question, :text, :page)
    assert_equal [ 5 ], found.first.memory_ids
    assert_equal "knee pain alone", found.last.text
    assert_equal({ id: 1, question: "knee pain", page: "p", sentence: "Yes." }, found.first.card)
  end

  def test_a_recall_that_fails_finds_nothing
    durable = Object.new.tap { |one| one.define_singleton_method(:recall) { |**| raise "down" } }

    assert_empty kept_with(durable).recall("q", reach:)
  end

  def test_letting_go_of_what_is_gone_already_is_no_error
    htm = Object.new.tap { |one| one.define_singleton_method(:forget) { raise HTM::NotFoundError, "no #{it}" } }

    assert_nil kept_with(Data.define(:htm).new(htm)).let_go(1)
  end
end
