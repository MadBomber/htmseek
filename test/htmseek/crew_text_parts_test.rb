# frozen_string_literal: true

require_relative "pins/pins_helper"

# The small methods of Htmseek::Crew that read text, evidence and entities
class CrewTextPartsTest < Minitest::Test
  include PinWorld

  Crew    = Htmseek::Crew
  Text    = Crew::Text
  Numbers = Crew::Numbers

  def data
    @data ||= PinWorld.dataset(articles: [ 1, 2 ], propositions: [ 11, 12 ], links: { 11 => 1, 12 => 1 },
                               entities: [ entity(1, "leukemia"), entity(2, "GATA1", "gene") ], mentions: { 1 => [ 1 ], 2 => [ 1, 2 ], 12 => [ 2 ] }, tags: [ tag(1, "a:balance") ], taggings: { 1 => [ 1 ] })
  end

  def test_a_number_is_brought_to_one_form
    assert_equal %w[1093 75 0.05 12], %w[1,093 75.0 0.050 12].map { Numbers.normal(it) }
  end

  def test_tens_with_and_without_a_unit
    assert_equal [ 40, 42, 90 ], [ Numbers.tens("forty", nil), Numbers.tens("forty", "two"), Numbers.tens("ninety", nil) ]
    assert_equal %w[42 7], Numbers.spelled("Forty-two of SEVEN")
  end

  def test_a_short_word_with_a_period_ends_no_sentence
    assert_equal [ "Drug A vs. Placebo by Dr. Lee helped.", "It did." ], Text.sentences("Drug A vs. Placebo by Dr. Lee helped. It did.")
  end

  def test_the_beginnings_of_the_longer_words
    assert_equal %w[treat leuke], Text.beginnings("It treats leukemia and treated leukemias")
  end

  def test_a_number_in_common_counts_more_than_a_word
    assert_equal 4, Text.nearness("Balance improved in 27 adults.", "balance 27")
    assert_equal 0, Text.nearness("Sleep was poor.", "balance")
  end

  def test_words_within_others
    assert Text.within?(%w[a], %w[a b])
    refute Text.within?(%w[a c], %w[a b])
    refute Text.within?([], %w[a b])
  end

  def test_some_names_and_how_many_more
    assert_equal "a, b", Text.some(%w[a b], 2)
    assert_equal "a, b and 1 more", Text.some(%w[a b c], 2)
  end

  # ── evidence ──

  def article(text, title: "On knees") = Crew::Evidence.new(id: 1, kind: "article", status: "asserted", title:, article_id: 1, year: 2020, text: "#{title}. #{text}")

  def test_the_whole_of_a_memory_is_its_text_unless_it_is_from_an_article
    fact = Crew::Evidence.new(id: 5, kind: "proposition", status: "extracted", text: "A fact.")

    assert_equal [ "A fact.", nil, 5 ], [ fact.whole, fact.article_id, fact.source_id ]
    assert_equal 1, Crew::Evidence.of(11, data).source_id
    assert_equal "  A fact. A fact.", fact.all_said
  end

  def test_what_every_memory_of_an_article_has_from_it
    source = Crew::Evidence.source_of(data.article_of(11))

    assert_equal [ 1, "Article 1", 2020 ], source.values_at(:article_id, :title, :year)
    assert_equal source[:whole], Crew::Evidence.of(1, data).text
  end

  def test_the_conclusion_is_the_last_sentence_about_the_study
    one = article("Knees were bent. Bending helped. The trial was registered.")

    assert_equal "Bending helped.", one.conclusion
    assert_equal "On knees. Knees were bent. Bending helped.", one.excerpt("knees bent", 2)
    assert_equal "On knees. Knees were bent.", one.excerpt("knees bent", 1)
  end

  def test_the_passage_of_a_citation_is_the_quoted_sentence_or_the_closest
    one = article("Knees were bent. Bending helped.")

    assert_equal "Bending helped.", one.passage("knees bent", "bending helped")
    assert_equal "Knees were bent.", one.passage("knees bent", nil)
  end

  def test_no_more_than_some_memories_of_one_article
    pool = Crew::Pool.new.tap { |all| all.add([ 11, 12, 1, 2 ].map { Crew::Evidence.of(it, data) }) }

    assert_equal [ 11, 2 ], pool.best(each: 1).map(&:id)
    assert_equal [ 11, 12, 1, 2 ], pool.best.map(&:id)
  end

  # ── entities ──

  def test_an_entity_among_some_articles
    leukemia = data.entities.find { it.name == "leukemia" }
    found    = Crew::Mentioned.of(leukemia, [ 2, 3 ])

    assert_equal [ "leukemia", 1, 0.5, [ -1, -0.5, "leukemia" ] ], [ found.name, found.count, found.share, found.rank ]
    assert_nil Crew::Mentioned.of(leukemia, [ 3 ])
  end

  def test_the_subject_itself_is_no_entity_of_its_articles
    mentions = Crew::Mentions.new(data)

    assert_equal %w[GATA1], mentions.entities("leukemia").map(&:name)
    assert_equal %w[GATA1], mentions.send(:candidates, [], "gene").map(&:name)
    assert_equal %w[leukemia], mentions.send(:named) { it == %w[leukemia] }.map(&:name)
    assert_includes mentions.send(:all_said_of, data.articles.first), "leukemia GATA1 balance"
  end

  def test_the_memory_that_says_most_about_an_entity
    library = Crew::Library.new(data, kept: nil)
    gata    = data.entities.find { it.name == "GATA1" }

    assert_equal 12, library.send(:memory_of, Crew::Mentioned.new(entity: gata, article_ids: [ 1, 2 ]), "x").id
    assert_equal 2, library.send(:memory_of, Crew::Mentioned.new(entity: gata, article_ids: [ 2 ]), "x").id
    assert_equal [ 12 ], library.send(:facts, gata, "x", 3).map(&:id)
  end
end
