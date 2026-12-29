# frozen_string_literal: true

require_relative "test_helper"
require_relative "pins/pins_helper"

# Questions to start from, in the words of a domain
class CrewStartersTest < Minitest::Test
  include PinWorld

  Starters = Htmseek::Crew::Starters

  # Three documents name a disease and a drug: leukemia in all, anemia in two, asthma in one
  def data(domain: Htmseek::Ward::DOMAIN, articles: [ 1, 2, 3, 4 ])
    PinWorld.dataset(articles:, domain:, entities: [ entity(1, "leukemia"), entity(2, "anemia"), entity(3, "asthma"), entity(4, "cytarabine", "chemical"), entity(5, "stroke") ],
                     mentions: { 1 => [ 1, 2, 3, 4 ], 2 => [ 1, 2, 4 ], 3 => [ 1, 4 ], 4 => [ 5 ] }.slice(*articles))
  end

  def test_what_is_named_most_together_with_an_answer_comes_first
    assert_equal [ { text: "What treats leukemia?", articles: 3 }, { text: "What treats anemia?", articles: 2 } ], Starters.new(data).to_a
  end

  def test_one_document_is_enough_when_there_is_no_other
    assert_equal [ "What treats anemia?", "What treats asthma?", "What treats leukemia?" ], Starters.new(data(articles: [ 1 ])).to_a.map { it[:text] }
  end

  def test_the_forms_take_turns
    ward  = Htmseek::Ward::DOMAIN
    other = Htmseek::QuestionForm.new(pattern: /\Awho has (?<name>.+?)\??\z/i, asks: "disease", answers: "chemical", text: "Who has %s?")

    assert_equal [ "What treats leukemia?", "Who has leukemia?", "What treats anemia?", "Who has anemia?" ],
                 Starters.new(data(domain: ward.with(questions: [ *ward.questions, other ]))).to_a.map { it[:text] }
  end

  def test_a_name_is_put_in_as_it_is
    form = Htmseek::Ward::DOMAIN.questions.first
    odd  = PinWorld.dataset(articles: [ 1 ], entities: [ entity(1, 'a\0%s'), entity(2, "b", "chemical") ], mentions: { 1 => [ 1, 2 ] })

    assert_equal [ 'What treats a\0%s?' ], Starters.new(odd).filled(form).map { it[:text] }
  end

  def test_a_domain_without_forms_offers_none
    assert_empty Starters.new(data(domain: Htmseek::Core::GENERAL)).to_a
    assert_empty Starters.new(data(articles: [])).to_a
  end
end
