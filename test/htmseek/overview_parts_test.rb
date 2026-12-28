# frozen_string_literal: true

require_relative "pins/pins_helper"

# The steps of Htmseek::Overview, each on its own
class HtmseekOverviewPartsTest < Minitest::Test
  include PinWorld

  Overview = Htmseek::Overview
  Topic    = Htmseek::Dataset::Topic

  # Two articles about sleep apnea and exercise; placebo and donepezil were given
  def data
    @data ||= PinWorld.dataset(
      entities: [ entity(1, "apnea"), entity(2, "donepezil", "chemical"), entity(3, "placebo", "chemical") ], tags: [ tag(7, "a:exercise"), tag(8, "a:exercise", mesh: false) ],
      mentions: { 1 => [ 1, 2, 3 ], 2 => [ 1 ] }, taggings: { 1 => [ 7, 8 ], 2 => [ 7 ] }
    )
  end

  def question(*articles) = Overview::Question.new(Topic.new(id: 0, name: "Apnea, sleep", article_ids: articles), data)

  def test_what_a_question_may_be_about
    treatment, substance, = Htmseek::Biomedical::DOMAIN.offers

    assert_equal({ "apnea" => [ 1, 2 ] }, question(1, 2).of_kind("disease"))
    assert_equal({ "donepezil" => [ 1 ] }, question(1, 2).firsts(substance))
    assert_equal({ "exercise" => [ 1, 2 ] }, question(1, 2).firsts(treatment))
    assert_equal({ "apnea" => [ 2 ] }, question(2).of_kind("disease"))
  end

  def test_each_kind_of_question
    treatment, substance, topic = Htmseek::Biomedical::DOMAIN.offers

    assert_equal "Does exercise help people with apnea?", question(1, 2).taken(treatment)[:text]
    assert_nil question(1, 2).taken(substance)
    assert_equal "What do the articles say about sleep and apnea?", question(1, 2).taken(topic)[:text]
    assert_nil question(1).taken(topic)
  end

  def test_spellings_of_one_name
    assert Overview::Question.same?("Down-Syndrome", "down syndrome ")
    refute Overview::Question.same?("down", "syndrome")
  end

  def test_counts = assert_equal({ articles: 2, propositions: 0, entities: 3, tags: 2 }, Overview.counts(data))

  def test_a_probe_needs_a_heading
    entity = data.entity(1)

    assert_nil Overview.probe(entity, nil)
    assert_equal({ name: "apnea", entity: 1, found: [ 1, 2 ], filed: [ 1, 2 ] }, Overview.probe(entity, [ data.tag(7), data.tag(7) ]))
  end

  def test_a_trend_is_the_articles_since_the_split
    trend = Overview.trend(Topic.new(id: 4, name: "t", article_ids: [ 1, 2, 3 ]), [ 3, 9 ])

    assert_equal({ id: 4, name: "t", of: 3, since: 1 }, trend)
    assert_equal [ 0.5, 4 ], Overview.rise({ since: 2, of: 4 })
  end

  def test_the_growing_topic_has_the_largest_share_and_of_equals_the_most_articles
    article = Data.define(:id, :year)
    world   = Data.define(:articles, :topics).new((1..14).map { article.new(it, it.even? ? 2024 : 2000) },
                                                  [ Topic.new(id: 0, name: "few", article_ids: [ 2, 4 ]), Topic.new(id: 1, name: "six", article_ids: (1..6).to_a),
                                                    Topic.new(id: 2, name: "eight", article_ids: (7..14).to_a) ])

    assert_equal({ id: 2, name: "eight", of: 8, since: 4 }, Overview.growing(world, 2020))
  end

  def test_a_line_is_drawn_until_both_ends_have_enough
    drawn = { 1 => 2, 2 => 1, 3 => 2 }

    assert Overview.draw?([ 1, 2 ], drawn, 2)
    assert_equal({ 1 => 3, 2 => 2, 3 => 2 }, drawn)
    refute Overview.draw?([ 1, 3 ], drawn, 2)
  end

  def test_only_lines_between_two_articles_count
    graph = { points: [ { id: 5, kind: "article" }, { id: 6, kind: "proposition" }, { id: 7, kind: "article" } ], layers: { similar: [ 0, 1, 0, 2 ] } }

    assert_equal [ [ 5, 7 ] ], Overview.article_pairs(graph)
  end
end
