# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Knowledge::Extractor#read_pair, through #triples
class ExtractorPinTest < Minitest::Test
  Extractor = Htmseek::Knowledge::Extractor
  Triple    = Extractor::Triple

  # @param specs [Array(String, String)] surface and type, the entity's id being its position from 1
  def triples(text, *specs, allows: ->(*) { true })
    mentions = specs.each_with_index.map { |(surface, type), i| Extractor::Mention.new(entity_id: i + 1, type:, surface:, at: text.index(surface)) }
    Extractor.new(Htmseek::Biomedical::DOMAIN.relations, allows:).triples(text, mentions)
  end

  def test_a_triple_has_the_words_between_without_their_spaces
    assert_equal [ Triple.new(subject_id: 1, subject_type: "chemical", predicate: :treats, object_id: 2, object_type: "disease", negated: false, cue_text: "treats") ],
                 triples("Cytarabine treats leukemia.", %w[Cytarabine chemical], %w[leukemia disease])
  end

  def test_a_cohort_needs_no_cue_and_the_one_studied_is_the_subject
    found = triples("Patients with trisomy developed leukemia.", %w[trisomy disease], %w[leukemia disease])

    assert_equal [ Triple.new(subject_id: 1, subject_type: "disease", predicate: :has_phenotype, object_id: 2, object_type: "disease", negated: false,
                             cue_text: "developed") ], found
  end

  def test_a_negated_cohort_reading
    found = triples("Patients with trisomy did not have leukemia.", %w[trisomy disease], %w[leukemia disease])

    assert_equal [ [ 1, :has_phenotype, 2, true ] ], found.map { it.deconstruct_keys(nil).values_at(:subject_id, :predicate, :object_id, :negated) }
  end

  def test_a_cohort_the_domain_refuses_is_read_by_its_cue_instead
    asked  = []
    allows = ->(subject, predicate, object) { asked << [ subject, predicate, object ] and predicate != :has_phenotype }
    triples("Patients with trisomy developed leukemia.", %w[trisomy disease], %w[leukemia disease], allows:)

    assert_equal %w[disease disease], asked.first.values_at(0, 2)
    assert_equal :has_phenotype, asked.first[1]
  end

  # "never" is not among the words that negate
  def test_never_does_not_negate
    refute triples("Patients with trisomy never had leukemia.", %w[trisomy disease], %w[leukemia disease]).first.negated
  end

  def test_nothing_the_domain_refuses
    assert_empty triples("Cytarabine treats leukemia.", %w[Cytarabine chemical], %w[leukemia disease], allows: ->(*) { false })
  end

  def test_six_words_between_are_read_and_seven_are_not
    near = "Cytarabine very clearly and quite often treats leukemia."
    far  = "Cytarabine very clearly and quite often also treats leukemia."

    assert_equal 1, triples(near, %w[Cytarabine chemical], %w[leukemia disease]).size
    assert_empty triples(far, %w[Cytarabine chemical], %w[leukemia disease])
  end

  def test_a_control_is_no_subject
    assert_empty triples("Placebo treats leukemia.", %w[Placebo chemical], %w[leukemia disease])
  end

  def test_a_name_inside_the_other_is_no_pair
    assert_empty triples("Myeloid leukemia causes leukemia.", [ "Myeloid leukemia", "disease" ], %w[leukemia disease])
  end

  def test_a_comparison_of_with_and_without_is_no_pair
    assert_empty triples("Cytarabine treats those with leukemia, not those without leukemia.", %w[Cytarabine chemical], %w[leukemia disease])
  end

  def test_each_pair_is_read_with_the_entities_in_the_order_of_the_text
    found = triples("Cytarabine treats leukemia and prevents anemia.", %w[anemia disease], %w[leukemia disease], %w[Cytarabine chemical])

    assert_equal [ [ 3, 2 ], [ 3, 1 ], [ 2, 1 ] ], found.map { [ it.subject_id, it.object_id ] }
  end
end
