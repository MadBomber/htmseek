# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Search: Request.from, .choices, .branches and what becomes of a row
class SearchPinTest < Minitest::Test
  include PinWorld

  Request = Htmseek::Search::Request

  def test_a_request_with_only_the_question
    assert_equal({ query: "knees", scope: "everything", limit: 10, timeframe: nil, now: nil, entity: nil, entity_type: nil, branch: nil, prefer: false,
                   status: nil, min_confidence: nil, rerank: nil }, Request.from({ "q" => " knees ", "unknown" => 1 }).to_h)
  end

  def test_a_request_with_everything
    given = { "q" => "knees", "scope" => "articles", "limit" => "12", "timeframe" => " 2020 ", "now" => "today", "entity" => "GATA1", "entity_type" => "gene",
              "branch" => "diseases:eye", "branch_mode" => "prefer", "status" => "asserted", "min_confidence" => 0.5, "rerank" => "on" }

    assert_equal({ query: "knees", scope: "articles", limit: 12, timeframe: "2020", now: "today", entity: "GATA1", entity_type: "gene", branch: "diseases:eye",
                   prefer: true, status: "asserted", min_confidence: 0.5, rerank: true }, Request.from(given).to_h)
  end

  def test_limits_are_kept_within_bounds_and_what_is_no_number_is_the_least
    { nil => 10, "" => 10, "  " => 10, 1 => 3, 500 => 30, "7" => 7, "many" => 3, "4.5" => 3, 8.9 => 8 }.each do |given, limit|
      assert_equal limit, Request.from({ "q" => "x", "limit" => given }).limit, given.inspect
    end
  end

  def test_rerank_is_on_off_or_unsaid
    assert_equal false, Request.from({ "q" => "x", "rerank" => "off" }).rerank
    assert_nil Request.from({ "q" => "x", "rerank" => true }).rerank
  end

  def test_a_question_that_is_no_text_is_read_as_text
    assert_equal "42", Request.from({ "q" => 42 }).query
    assert_equal "x" * 1000, Request.from({ "q" => "x" * 1000 }).query
  end

  def test_what_is_refused_and_in_what_words
    { {} => "Type what to look for.",
      { "q" => "x" * 1001 } => "That is too long to search for. Shorten it to 1,000 characters.",
      { "entity" => 5 } => '"entity" is not text.',
      { "q" => "x", "status" => [], "now" => 1 } => '"now" is not text.' }.each do |given, words|
      assert_equal words, assert_raises(Htmseek::Search::Refused) { Request.from(given) }.message
    end
  end

  # Three articles in eye, one of them lower in the tree, and two in blood
  def data
    @data ||= PinWorld.dataset(
      articles: [ 1, 2, 3 ], entities: [ entity(1, "zeta", "gene"), entity(2, "Beta"), entity(3, "alpha") ],
      mentions: { 1 => [ 1, 2, 3 ], 2 => [ 1 ], 3 => [ 1 ] },
      tags: [ tag(1, "diseases:eye-pain:left:far"), tag(2, "diseases:blood"), tag(3, "free:form", mesh: false) ],
      taggings: { 1 => [ 1, 2, 3 ], 2 => [ 1, 2, 3 ], 3 => [ 1, 3 ] }
    )
  end

  def test_branches_are_the_first_two_levels_that_three_articles_are_in
    assert_equal [ { path: "diseases", label: "Diseases", level: 1, articles: 3 }, { path: "diseases:eye-pain", label: "Eye pain", level: 2, articles: 3 } ],
                 Htmseek::Search.branches(data)
    assert_equal %w[diseases diseases:blood diseases:eye-pain], Htmseek::Search.branches(data, least: 2).map { it[:path] }
  end

  Config = Data.define(:rerank_enabled, :reranker, :rerank, :embedding, :tag)
  Named  = Data.define(:model)
  Bound  = Data.define(:max_adjustment)

  # entity_types are pairs of type and count, the commonest first
  def test_choices_as_a_whole
    config = Config.new(rerank_enabled: nil, reranker: Object.new, rerank: Bound.new(0.1), embedding: Named.new("embed"), tag: Named.new("tagger"))
    asked  = nil
    labels = ->(paths) { (asked = paths) && { "diseases" => { label: "Diseases [C]" } } }

    assert_equal({ entity_types: [ [ "disease", 2 ], [ "gene", 1 ] ],
                   branches: [ { path: "diseases", label: "Diseases [C]", level: 1, articles: 3 }, { path: "diseases:eye-pain", label: "Eye pain", level: 2, articles: 3 } ],
                   entities: %w[zeta Beta alpha], rerank: { on: false, scorer: true, bound: 0.1 }, embedding: "embed", tag_model: "tagger" },
                 Htmseek::Search.choices(data, config:, labels:))
    assert_equal %w[diseases diseases:eye-pain], asked
  end

  # ── a row of a recall ──

  def present(*rows, **given)
    HTM::SequelConfig.establish_connection! unless HTM::SequelConfig.db
    search = Htmseek::Search.new({ "q" => "knees" }.merge(given.transform_keys(&:to_s)), world, memory: nil)
    search.present(rows)
  end

  def world = @world ||= PinWorld.dataset(articles: [ 1 ], propositions: [ 11, 12, 13 ], links: { 11 => 1, 12 => 1, 13 => 1 })

  def test_everything_a_row_becomes
    row = { "id" => 11, "match_type" => "both", "relevance" => "7.126", "rerank_factor" => 1.05, "collapsed" => [ { "id" => 12 }, { "id" => 13 } ],
            "explain" => { "searches" => { "vector" => { "rank" => 2, "score" => "0.123456", "rrf_term" => 0.0161290 } }, "rrf_score" => 0.032 } }

    assert_equal [ { id: 11, kind: "proposition", text: "Fact 11.", article_id: 1, title: "Article 1", year: 2020, venue: "Blood", match: "both",
                    searches: { "vector" => { rank: 2, score: 0.1235, points: 16.13 } }, points: 32.0, relevance: 7.13, adjusted: 5.0, stands_for: [ 12, 13 ].map { { kind: "proposition", id: it } } } ],
                 present(row)
  end

  def test_an_article_with_nothing_said_about_it
    assert_equal [ { id: 1, kind: "article", text: "Article 1", article_id: 1, title: "Article 1", year: 2020, venue: "Blood", match: nil, searches: {},
                    points: nil, relevance: nil, adjusted: nil, stands_for: [] } ], present({ "id" => 1 })
  end

  def test_a_search_without_score_or_term
    found = present({ "id" => 1, "explain" => { "searches" => { "fulltext" => { "rank" => 1 } } } })

    assert_equal({ "fulltext" => { rank: 1, score: nil, points: nil } }, found.first[:searches])
  end

  def test_rows_of_no_article_are_left_out_before_the_limit
    rows = [ { "id" => 999 } ] + [ 11, 1, 1, 12, 13 ].map { { "id" => it } }

    assert_equal [ 11, 1, 12 ], present(*rows, limit: 3).map { it[:id] }
  end
end
