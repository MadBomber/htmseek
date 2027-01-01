# frozen_string_literal: true

require_relative "test_helper"

# What the robots are told, in the words of each domain. What the biomedical one
# makes of it is in test/installed of htmseek-biomedical.
class CrewWordsTest < Minitest::Test
  Crew  = Htmseek::Crew
  Words = Crew::Words
  Run   = Data.define(:words)

  GENERAL = Htmseek::Core::GENERAL
  GARDEN  = Htmseek::Garden::DOMAIN
  MEDICAL = /\b(?:medic\w*|diseases?|drugs?|genes?|chemicals?|treatments?|patients|PubMed|MeSH|journals?|abstracts?|leukemia|asthma)\b/i

  def bare     = Words.new(Htmseek::Domain.new(name: "bare", title: "Bare", profiles: %w[general]))
  def general  = Words.new(GENERAL)
  def garden   = Words.new(GARDEN)

  # @return [Array<String>] all that a robot reads which is not from the memory
  def told(words)
    texts = [ Crew::Planner, Crew::Librarian, Crew::Cataloguer, Crew::Analyst, Crew::Writer, Crew::Skeptic ].map { it::PROMPT }
    texts += [ Crew::Writer::COUNTED, Crew::Skeptic::STRICT, Crew::Skeptic::OPENING, Crew::Skeptic::ANSWERS ]
    tools = %i[Plan LookUp ListEntities DrawChart].map { Crew::Tools.const_get(it).new(Run.new(words)) }
    texts.map { words.put(it, count: 3, years: "2001", topics: "x", question: "Why?") } + tools.map { "#{it.description} #{JSON.generate(it.parameters_schema)}" }
  end

  def test_the_general_domain_speaks_of_nothing_medical
    [ general, bare ].each { |words| told(words).each { |text| refute_match MEDICAL, text } }
  end

  def test_no_sentence_has_a_hole_where_a_word_is_missing
    [ general, bare, garden ].each { |words| told(words).each { |text| refute_match(/ {2}\S| [,.?;]|%<|\(\)|about\.|such as\W*"/, text.gsub(/^ +/, "")) } }
  end

  def test_the_words_of_a_domain_are_in_the_instructions
    writer = garden.put(Crew::Writer::PROMPT)

    assert_includes writer, "You answer a question for a gardener, from numbered memories"
    assert_includes writer, "the same people, the same plant and the same treatment"
    assert_includes writer, "It counts notes in this memory. If a chart lists"
    assert_includes writer, "The plants in the most notes here are A, B and C"
    assert_includes garden.put(Crew::Planner::PROMPT, count: 3, years: "2001", topics: "x"), "a memory of 3 garden notes (2001)"
    assert_includes Words.new(GARDEN, origin: Htmseek::Registry::Origin.new(corpus: "Kew", text: "entry")).put(Crew::Planner::PROMPT, count: 3, years: "2001", topics: "x"), "in the words an entry would use"
  end

  def test_what_a_question_may_name_is_made_of_the_kinds
    assert_equal [ "plants, pests or soils", "plant, pest or soil" ], [ garden.several_named, garden.one_named ]
    assert_equal [ "names", "name" ], [ bare.several_named, bare.one_named ]
    assert_equal({ "plant" => "plants", "pest" => "pests", "soil" => "soils" }, garden.types)
    assert_equal "pest: animals and diseases", garden.stand_for
    assert_nil general.stand_for
  end

  def test_a_question_for_a_number_of_documents_is_known_by_its_words
    [ "How many notes are about slugs?", "In how many garden notes is mint named?", "how many of the notes name a rose", "What is the number of notes from 2020?",
      "How many documents are there?", "How many different notes name it?" ].each { assert garden.count_wanted?(it), it }
    assert general.count_wanted?("How many documents are about slugs?")
  end

  # The texts answer these, or the planner has to say what is meant
  def test_a_number_of_something_else_is_no_number_of_documents
    [ "How many slugs were in the notes?", "How many plants named in notes are roses?", "How many notes did the gardener write?", "Which notes are about slugs?",
      "How many notebooks are there?", "How often is mint watered?", "" ].each { refute garden.count_wanted?(it), it }
    refute general.count_wanted?("How many notes are about slugs?"), "general documents are not called notes"
  end

  def test_a_colour_is_a_place = assert_equal([ "token:c2", nil ], [ garden.color("pest"), garden.color("gene") ])

  def test_what_an_answer_was_written_from
    notes = Htmseek::Registry::Origin.new(corpus: "Kew", text: "note")

    assert_equal [ "Kew notes", "documents" ], [ Words.new(GARDEN, origin: notes).texts, general.texts ]
  end

  def test_the_charts_of_a_collection_are_those_it_has_something_for
    court = Htmseek::Facet.new(key: "court", label: "Court", type: :text, narrow: true)

    assert_equal %w[articles_by_year entities topics], Crew::Chart.menu(general).keys
    assert_equal %w[articles_by_year entities beds courts topics], Crew::Chart.menu(Words.new(GARDEN, facets: [ court ])).keys
  end

  def test_words_that_name_everything_are_the_domain_s_own
    assert_includes garden.everything, "plant"
    refute_includes garden.everything, "drug"
    refute_includes general.everything, "plant"
  end

  # A domain that lists no kinds has nothing to choose a type from
  def test_without_kinds_there_is_no_type_to_choose
    assert_equal %i[shows about], Crew::Tools::DrawChart.new(Run.new(bare)).shape[:properties].keys
  end
end
