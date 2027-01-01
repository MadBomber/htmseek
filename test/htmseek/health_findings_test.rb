# frozen_string_literal: true

require_relative "test_helper"
require "minitest/mock"

# The sentences of each finding, and the small steps behind the numbers
class HealthFindingsTest < Minitest::Test
  Findings = Htmseek::Health::Findings

  def test_memories_without_a_document_are_told_with_what_to_do
    assert_nil Findings.loose({ loose: 0 })
    found = Findings.loose({ loose: 3 })

    assert_equal [ "know", "3 memories belong to no document" ], [ found.level, found.title ]
    assert_includes found.advice, "attach a source of the kind Memories of HTM to another collection"
    assert_equal "1 memory belongs to no document", Findings.loose({ loose: 1 }).title
  end

  def test_authorities_are_named_with_their_records
    assert_equal "MeSH (12 records), own (1 record)", Findings.authorities({ "MeSH" => 12, "own" => 1 })
  end

  def test_identifiers_say_how_many_are_linked
    counts = { entities: 9, known: 0, could: 3, records: 7 }

    assert_includes Findings.unidentified(counts, "x").meaning, "No entity is linked to them yet, although 3 of 9 names"
    assert_includes Findings.unidentified(counts.merge(known: 1), "x").meaning, "Only 1 entity is linked"
    assert_equal "good", Findings.identifiers({ identifiers: counts.merge(could: 0), authorities: {} }).level
  end

  def test_home_made_tags_are_only_a_problem_when_they_repeat_mesh
    apart  = Findings.homemade({ vocabulary: { title: "MeSH", own: 5, same: 0, filed: 7, terms: 1000 } })
    repeat = Findings.homemade({ vocabulary: { title: "MeSH", own: 5, same: 1, filed: 7, terms: 1000 } })

    assert_equal [ "know", nil, nil ], [ apart.level, apart.advice, apart.figure ]
    assert_equal [ "act", { part: 1, whole: 5 } ], [ repeat.level, repeat.figure ]
    assert_equal "7 tags come from MeSH, 0.7% of its 1,000 terms. The model made up 5 more.", apart.meaning
    assert_nil Findings.homemade({ vocabulary: { own: 5, same: 0, filed: 0, terms: 0 } })
  end

  def test_coverage_counts_the_propositions_without_an_entity
    numbers = ->(have, all) { { coverage: [ { id: "entities", propositions: { have:, of: all } } ] } }

    assert_equal({ part: 3, whole: 9 }, Findings.coverage(numbers.call(6, 9)).figure)
    assert_nil Findings.coverage(numbers.call(9, 9))
    assert_nil Findings.coverage({ coverage: [] })
  end

  def test_one_way_of_making_vectors_names_its_prefix
    assert_equal "One model, nomic, made all 1,200, each with the prefix “q:”.", Findings.one_way(1200, { model: "nomic", prefix: "q: " }).meaning
    assert_equal "One model, nomic, made all 2.", Findings.one_way(2, { model: "nomic", prefix: nil }).meaning
  end

  def test_a_date_of_its_own_with_the_example_of_the_domain
    said = ->(**more) { Findings.times({ times: { "inferred" => 2 }, **more }).meaning }

    assert_match(/from the words themselves\.\z/, said.call)
    assert_match(/from the words themselves, such as the day it was sown\.\z/, said.call(dated: "the day it was sown"))
    assert_nil Htmseek::Health.dated("garden")
    assert_nil Htmseek::Health.dated("one that is gone")
  end

  def test_a_torn_index_is_told_from_a_crowded_one
    torn, crowded = %i[torn crowded].map { Findings.index({ index: it }) }

    assert_equal [ "act", "know" ], [ torn.level, crowded.level ]
    assert_includes torn.advice, "VACUUM nodes"
    assert_nil crowded.advice
    assert_nil Findings.index({ index: nil })
  end

  def test_no_vectors_at_all_is_no_good_news
    assert_equal "act", Findings.embeddings({ embeddings: { with: 0, stale: 0, profiles: [] } }).level
  end

  def test_what_was_concluded_and_what_lost_its_article
    assert_equal "2 memories are a conclusion", Findings.conclusions(2).first
    assert_equal "9 were extracted from them, and every one leads back to its article.", Findings.origins(9, 9)
    assert_equal "9 were extracted from them, but 2 no longer lead back to an article.", Findings.origins(9, 7)
  end

  def test_a_table_is_counted_under_its_heap
    storage = Htmseek::Health::Storage

    assert_equal [ "Tags", "Everything else" ], %w[node_tags schema_info].map { storage.heap(it) }
    assert_equal({ bytes: 3, indexes: 1 }, storage.weight([ { bytes: 1, indexes: 0 }, { bytes: 2, indexes: 1 } ]))
  end

  def test_coverage_of_a_kind_that_is_not_there_is_nothing
    assert_equal({ have: 0, of: 0 }, Htmseek::Health::Coverage.having(nil, :tags))
    assert_equal({ have: 2, of: 5 }, Htmseek::Health::Coverage.having({ every: 5, tags: 2 }, :tags))
  end

  def test_how_often_memories_were_asked_for
    assert_equal 5, Htmseek::Health::Life.asked_for({ 0 => 9, 2 => 4, 7 => 1 }, 2..)
  end

  def test_a_fresh_report_reads_the_numbers_again
    health = Htmseek::Health
    place  = Data.define(:id, :namespace, :answers_namespace, :revision, :ground).new(id: 0, namespace: "n", answers_namespace: "a", revision: 1, ground: { domain: "general", kinds: [] })
    builds = 0
    health.stub(:build, ->(_) { builds += 1 }) do
      health::Numbers.stub(:new, Data.define(:read).new(read: {})) do
        health.fresh_report(place)

        assert_equal [ 1, 1, 2 ], [ health.report(place), health.report(place), health.fresh_report(place) ]
      end
    end
  ensure
    health.reset!
  end
end
