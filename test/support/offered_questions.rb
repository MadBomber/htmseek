# frozen_string_literal: true

require_relative "../htmseek/pins/pins_helper"

# Htmseek::Overview.question, with the offers of the +domain+ of who includes it:
# one of a treatment, one of a substance and one of what the topic is about
module OfferedQuestions
  include PinWorld

  # Articles 1 to 3; +about+ says which of them name an entity or have a tag
  def world(entities: [], tags: [], about: {}, tagged: {})
    invert = ->(map) { [ 1, 2, 3 ].to_h { |article| [ article, map.select { |_, found| found.include?(article) }.keys ] } }
    PinWorld.dataset(domain:, articles: [ 1, 2, 3 ], entities:, tags:, mentions: invert.(about), taggings: invert.(tagged))
  end

  def ask(data, name: "sleep, apnea", articles: [ 1, 2, 3 ])
    Htmseek::Overview.question(Htmseek::Dataset::Topic.new(id: 4, name:, article_ids: articles), data)
  end

  def disease = entity(1, "obesity")
  def drug(id = 2, name = "donepezil") = entity(id, name, "chemical")

  def test_a_treatment_is_a_mesh_heading_that_ends_like_one
    %w[therapy training exercise rehabilitation vaccination].each do |ending|
      data = world(entities: [ disease, drug ], tags: [ tag(7, "a:speech-#{ending}") ], about: { 1 => [ 1, 2 ], 2 => [ 1, 2 ] }, tagged: { 7 => [ 1, 2 ] })

      assert_equal({ text: "Does speech #{ending} help people with obesity?", topic: 4, articles: 2, about: "speech #{ending}" }, ask(data), ending)
    end
  end

  def test_a_free_tag_or_another_heading_is_no_treatment
    [ tag(7, "a:speech-therapy", mesh: false), tag(7, "a:therapy-dogs") ].each do |other|
      data = world(entities: [ disease, drug ], tags: [ other ], about: { 1 => [ 1, 2 ], 2 => [ 1, 2 ] }, tagged: { 7 => [ 1, 2 ] })

      assert_equal "What do the trials report about donepezil in obesity?", ask(data)[:text]
    end
  end

  def test_without_a_treatment_a_substance_is_asked_about
    data = world(entities: [ disease, drug ], about: { 1 => [ 1, 2, 3 ], 2 => [ 2, 3 ] })

    assert_equal({ text: "What do the trials report about donepezil in obesity?", topic: 4, articles: 2, about: "donepezil" }, ask(data))
  end

  def test_placebo_is_no_substance
    data = world(entities: [ disease, drug(2, "Placebo") ], about: { 1 => [ 1, 2 ], 2 => [ 1, 2 ] })

    assert_equal "What do the articles say about sleep and obesity?", ask(data)[:text]
  end

  def test_the_pair_in_most_articles_wins_and_the_first_of_equals
    data = world(entities: [ disease, entity(3, "dementia"), drug, drug(4, "memantine") ], about: { 1 => [ 1, 2, 3 ], 3 => [ 1, 2 ], 2 => [ 1, 2 ], 4 => [ 1, 2, 3 ] })

    assert_equal [ "What do the trials report about memantine in obesity?", 3 ], ask(data).values_at(:text, :articles)
  end

  def test_both_must_share_two_articles_of_the_topic
    data = world(entities: [ disease, drug ], about: { 1 => [ 1, 2 ], 2 => [ 2, 3 ] })

    assert_equal "What do the articles say about sleep and obesity?", ask(data)[:text]
    assert_nil ask(data, articles: [ 1 ])
  end

  def test_with_a_disease_alone_the_first_other_term_of_the_topic_is_asked_about
    data = world(entities: [ disease ], about: { 1 => [ 1, 2 ] })

    assert_equal({ text: "What do the articles say about apnea and obesity?", topic: 4, articles: 2, about: "apnea" }, ask(data, name: "Obesity, apnea, sleep"))
  end

  def test_no_question_when_the_topic_has_no_other_term
    assert_nil ask(world(entities: [ disease ], about: { 1 => [ 1, 2 ] }), name: "Obesity")
  end

  def test_no_question_without_a_disease
    assert_nil ask(world(entities: [ drug ], about: { 2 => [ 1, 2, 3 ] }))
  end

  def test_two_spellings_of_one_thing_are_no_pair
    data = world(entities: [ disease, drug(2, "Obesity") ], about: { 1 => [ 1, 2 ], 2 => [ 1, 2 ] })

    assert_equal "What do the articles say about sleep and obesity?", ask(data)[:text]
  end
end
