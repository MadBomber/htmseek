# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Htmseek::Health: Numbers, Life and Notes, on rows made here
class HealthPinTest < Minitest::Test
  include PinDatabase
  include PinWorld

  Numbers = Htmseek::Health::Numbers
  Life    = Htmseek::Health::Life
  Notes   = Htmseek::Health::Notes

  # The memory's namespace is the test's own while it runs
  def alone(&) = in_memory { HTM.with_namespace(@namespace, &) }

  def lists   = Htmseek::Health::Lists.new(vocabularies: [ Htmseek::Vocabulary.new(name: "v-#{@namespace}", title: "V") ], authorities: { "mesh" => "MeSH" })
  def numbers = Numbers.new(HTM.db, spaces: [ @namespace ], lists:)

  def test_coverage_counts_articles_and_propositions_that_have_each_thing
    alone do
      article = insert_article("a")
      insert(:node_links, from_node_id: insert_node("p", epistemic_status: "extracted"), to_node_id: article, kind: "derived_from", process: "proposition_job")
      tag = insert(:tags, name: "t-#{@namespace}", namespace: @namespace)
      insert(:node_tags, node_id: article, tag_id: tag)

      tags = numbers.coverage.find { it[:id] == "tags" }
      assert_equal({ id: "tags", name: "Tags", articles: { have: 1, of: 1 }, propositions: { have: 0, of: 1 } }, tags)
      assert_equal %w[embedding related tags filed entities], numbers.coverage.map { it[:id] }
    end
  end

  def test_coverage_of_nothing
    alone { assert_equal [ { have: 0, of: 0 } ] * 2, numbers.coverage.first.values_at(:articles, :propositions) }
  end

  def test_vocabulary_compares_the_tags_of_the_model_with_mesh
    alone do
      terms = numbers.vocabulary[:terms]
      term  = insert(:vocabulary_terms, vocabulary: "v-#{@namespace}", external_id: "X1", label: "Zyx #{@namespace}", path: "z:#{@namespace}")
      insert(:tags, name: "a:zyx-#{@namespace.tr(' ', '-')}", namespace: @namespace)
      insert(:tags, name: "b:other-#{@namespace}", namespace: @namespace)
      insert(:tags, name: "c:term-#{@namespace}", namespace: @namespace, vocabulary_term_id: term)

      found = numbers.vocabulary
      assert_equal [ 2, 1, terms + 1 ], found.values_at(:own, :filed, :terms)
    end
  end

  def test_memories_that_no_document_holds_are_told_apart
    alone do
      link    = ->(from, to) { insert(:node_links, from_node_id: from, to_node_id: to, kind: "derived_from", process: "proposition_job") }
      article = insert_article("a")
      note    = insert_node("a note", epistemic_status: "asserted")
      insert_node("a part of a file", epistemic_status: "extracted")
      insert_node("a conclusion", epistemic_status: "inferred")
      link.(insert_node("said by the article", epistemic_status: "extracted"), article)
      link.(insert_node("said by the note", epistemic_status: "extracted"), note)
      found = numbers.read

      assert_equal [ 2, 1, { "asserted" => 1, "extracted" => 1, "inferred" => 1 } ], found.values_at(:loose, :rooted, :epistemics)
      assert_equal [ 1, 1 ], found[:coverage].first.values_at(:articles, :propositions).map { it[:of] }
      assert_equal [ 1, 1 ], Life.timeline(@namespace, HTM.db)[:lanes].select { %w[article proposition].include?(it[:kind]) }.map { it[:total] }
    end
  end

  def test_rooted_counts_propositions_whose_article_is_still_there
    alone do
      article = insert_article("a")
      gone    = insert_article("g", deleted_at: Time.now)
      [ article, article, gone ].each_with_index do |to, i|
        from = insert_node("p#{i}", epistemic_status: "extracted")
        insert(:node_links, from_node_id: from, to_node_id: to, kind: "derived_from")
      end

      assert_equal 2, numbers.rooted
    end
  end

  def test_namespaces_and_storage
    alone do
      insert_node("a")
      insert_node("b", deleted_at: Time.now)

      assert_includes numbers.namespaces, { name: @namespace, memories: 1, forgotten: 1 }
      storage = numbers.storage
      assert_includes storage.map { it[:name] }, "Memories and their vectors"
      assert_equal storage.map { -it[:bytes] }.sort, storage.map { -it[:bytes] }
    end
  end

  def test_a_whole_reading_has_every_number
    alone do
      found = numbers.read

      assert_equal %i[hygiene identifiers authorities vocabulary coverage embeddings index epistemics loose rooted times merged storage namespaces], found.keys
      assert_equal({ with: 0, stale: found[:embeddings][:stale], profiles: [] }, found[:embeddings])
      assert_equal 0, found[:identifiers][:entities]
    end
  end

  def test_stretches_cut_out_long_pauses
    assert_equal [ { from: 0, until: 600 }, { from: 10_000, until: 10_300 } ], Life.stretches([ 10_000, 0, 300, 0 ])
    assert_equal [ { from: 0, until: 3000 } ], Life.stretches([ 0, 2700 ])
    assert_empty Life.stretches([])
  end

  def test_the_timeline_has_only_lanes_with_something_in_them
    alone do
      insert_article("a", created_at: Time.at(1_000_000_000))
      insert(:tags, name: "t-#{@namespace}", namespace: @namespace, created_at: Time.at(1_000_000_000))
      found = Life.timeline(@namespace, HTM.db)
      mine  = found[:lanes].to_h { [ it[:kind], it ] }

      assert_equal({ kind: "article", name: "Articles", total: 1, bins: [ { at: 999_999_900, count: 1 } ] }, mine["article"])
      assert_equal 1, mine["tag"][:total]
      refute mine.key?("proposition")
      assert_equal 300, found[:bin]
    end
  end

  def data = @data ||= PinWorld.dataset(articles: [ 1 ], propositions: [ 11 ], links: { 11 => 1 })

  def test_a_memory_the_page_knows
    assert_equal({ kind: "article", id: 1, name: "Article 1", article_id: 1 }, Life.memory(data, 1))
    assert_equal({ kind: "proposition", id: 11, name: "Fact 11.", article_id: 1 }, Life.memory(data, 11))
    assert_nil Life.memory(data, 99)
  end

  def test_recalls_and_what_came_back_most
    entry = ->(id, strategy, nodes) { { id:, query: "q", strategy:, robot: "R", created_at: Time.at(0).utc, result_count: nodes.size, node_ids: nodes } }
    log   = [ entry.(2, "vector", [ 11, 11, 1, 99 ]), entry.(1, "hybrid", [ 11 ]) ]

    found = HTM::RecallLog.stub(:recent, log) { Life.recalls(data, limit: 1) }

    assert_equal 2, found[:total]
    assert_equal [ 2 ], found[:recalls].map { it[:id] }
    assert_equal [ 4, [ 1 ] ], found[:recalls].first.values_at(:count, :articles)
    assert_equal 3, found[:recalls].first[:found].size
    assert_equal({ "vector" => 1, "hybrid" => 1 }, found[:strategies])
    assert_equal [ [ 11, 2 ], [ 1, 1 ] ], found[:returned].map { it.values_at(:id, :count) }
  end

  def test_heat_groups_memories_by_how_often_they_were_asked_for
    alone do
      insert_node("never")
      insert_node("once", access_count: 1, last_accessed: Time.now)
      insert_node("often", access_count: 7, last_accessed: Time.now)
      found = Life.heat(data, HTM.db)

      assert_equal [ 1, 1, 1 ], found[:groups].map { it[:count] }
      assert_kind_of Integer, found[:cold_after_days]
    end
  end

  def test_a_note_says_what_it_rests_on
    row = { id: 5, content: "Why?\n\nBecause.", epistemic_status: "inferred", confidence: 0.8765, created_at: Time.at(0).utc, deleted_at: nil,
            metadata: { "question" => "Why?", "reasoning" => "r", "page" => "p", "memory_ids" => [ 11, "x" ], "evidence" => "1", "article_ids" => [ 1 ] } }
    note = Notes.new("atlas").note(row, [ 11 ], data)

    assert_equal [ "Because.", "Why?", "r", "p", 0.88, false ], note.values_at(:text, :question, :why, :page, :confidence, :forgotten)
    assert_equal [ 11, 1 ], note[:evidence].map { it[:id] }
    assert_equal HTM::Epistemics::WORDS.fetch("inferred"), note[:status]
  end

  def test_the_notes_are_those_of_htmseek_newest_first_forgotten_ones_too
    in_memory do
      old = insert_node("old", namespace: "atlas", created_at: Time.now + 10, epistemic_status: "inferred", deleted_at: Time.now)
      new = insert_node("new", namespace: "atlas", created_at: Time.now + 20, epistemic_status: "inferred")
      about = insert_node("about")
      insert(:node_links, from_node_id: new, to_node_id: about, kind: "derived_from")
      found = Notes.new("atlas").all(data, HTM.db).select { [ old, new ].include?(it[:id]) }

      assert_equal [ new, old ], found.map { it[:id] }
      assert_equal [ false, true ], found.map { it[:forgotten] }
    end
  end

  def test_forget_and_restore_go_to_the_memory_of_htmseek
    asked = []
    htm   = Object.new
    htm.define_singleton_method(:forget) { asked << [ :forget, it ] }
    htm.define_singleton_method(:restore) { asked << [ :restore, it ] }
    with  = lambda do |namespace: nil, &block|
      asked << namespace
      block.call(htm)
    end

    Htmseek::Memory.stub(:with, with) { [ Notes.new("atlas").forget(3), Notes.new("atlas").restore(3) ] }

    assert_equal [ "atlas", [ :forget, 3 ], "atlas", [ :restore, 3 ] ], asked
  end
end
