# frozen_string_literal: true

# Sentences, and what is to be read in them. The core's tests read them with the
# wording of a made-up domain and the biomedical plugin's with its own, so a rule
# is held against every one of them. Who includes a module says which: +domain+.
module Sentences
  # With mentions named by their surface, and a small allows() in place of the domain's profile
  module Relations
    Extractor = Htmseek::Knowledge::Extractor

    # A permissive domain for most tests: it allows the pairs these sentences use.
    ALLOW = lambda do |subject, predicate, object|
      {
        treats: [ %w[chemical disease] ],
        causes: [ %w[chemical disease], %w[gene disease], %w[variant disease] ],
        has_phenotype: [ %w[disease disease] ],
        biomarker_for: [ %w[gene disease], %w[chemical disease] ],
        gene_associated_with_condition: [ %w[gene disease] ],
        regulates: [ %w[gene gene], %w[chemical gene], %w[chemical biological_process], %w[gene biological_process] ],
        interacts_with: [ %w[chemical chemical], %w[gene gene], %w[chemical gene], %w[gene chemical] ],
        expressed_in: [ %w[gene anatomy], %w[gene cell_type] ],
        part_of: [ %w[anatomy anatomy], %w[biological_process biological_process] ]
      }.fetch(predicate, []).include?([ subject.to_s, object.to_s ])
    end

    def extractor = Extractor.new(domain.relations, allows: ALLOW)

    def read(text, *specs) = extractor.triples(text, mentions(text, *specs))

    def only(text, *specs)
      found = read(text, *specs)
      assert_equal 1, found.size, "expected one triple, got #{found.map { [ it.subject_type, it.predicate, it.object_type ] }}"
      found.first
    end

    # ── Rules: cues and direction ──

    def test_reads_treats_forward
      triple = only("Cytarabine treats leukemia.", [ "Cytarabine", :chemical ], [ "leukemia", :disease ])
      assert_equal :treats, triple.predicate
      refute triple.negated
    end

    def test_reads_treats_reverse_when_the_chemical_comes_second
      triple = only("Children were treated with sildenafil.", [ "Children", :disease ], [ "sildenafil", :chemical ])
      assert_equal :treats, triple.predicate
      assert_equal "sildenafil", the_surface(triple.subject_id)
    end

    def test_reads_causes_in_both_directions
      forward = only("GATA1 causes leukemia.", [ "GATA1", :gene ], [ "leukemia", :disease ])
      assert_equal :causes, forward.predicate
      reverse = only("Pancreatitis caused by alcohol.", [ "Pancreatitis", :disease ], [ "alcohol", :chemical ])
      assert_equal :causes, reverse.predicate
      assert_equal "alcohol", the_surface(reverse.subject_id) # the chemical is the cause
    end

    # ── negation ──

    def test_marks_negation_in_the_between_text
      triple = only("Cytarabine did not treat leukemia.", [ "Cytarabine", :chemical ], [ "leukemia", :disease ])
      assert_equal :treats, triple.predicate
      assert triple.negated
    end

    # ── has_phenotype and the cohort rule ──

    def test_cohort_before_sets_the_subject
      triple = only("Children with Down syndrome often have strabismus.",
                    [ "Down syndrome", :disease ], [ "strabismus", :disease ])
      assert_equal :has_phenotype, triple.predicate
      assert_equal "Down syndrome", the_surface(triple.subject_id)
    end

    def test_adjectival_cohort_is_the_base_condition
      # "Down syndrome patients with X": Down syndrome is the population, X the finding
      triple = only("Down syndrome patients with congenital heart disease were studied.",
                    [ "Down syndrome", :disease ], [ "congenital heart disease", :disease ])
      assert_equal "Down syndrome", the_surface(triple.subject_id)
      assert_equal "congenital heart disease", the_surface(triple.object_id)
    end

    def test_two_separate_cohorts_yield_nothing
      assert_empty read("People with asthma and people with eczema were enrolled.",
                        [ "asthma", :disease ], [ "eczema", :disease ])
    end

    def test_an_enumeration_is_not_a_phenotype
      assert_empty read("Patients with low back pain, long COVID, and diabetes joined.",
                        [ "low back pain", :disease ], [ "diabetes", :disease ])
    end

    def test_two_conditions_sharing_one_cohort_noun_are_not_a_phenotype
      # "DiGeorge syndrome and Down syndrome patients": one trailing cohort noun
      # over two base conditions joined by "and" — neither is a finding of the other
      assert_empty read("DiGeorge syndrome and Down syndrome patients were enrolled.",
                        [ "DiGeorge syndrome", :disease ], [ "Down syndrome", :disease ])
    end

    def test_a_with_without_contrast_is_not_a_relation
      # a trial comparing arms, not one condition having another
      assert_empty read("Mucositis was increased in patients with Down syndrome compared with patients without Down syndrome.",
                        [ "Mucositis", :disease ], [ "Down syndrome", :disease ])
    end

    # ── guards ──

    def test_a_name_inside_another_is_not_a_relation
      assert_empty read("Myeloid leukemia of Down syndrome resembles myeloid leukemia.",
                        [ "Myeloid leukemia of Down syndrome", :disease ], [ "myeloid leukemia", :disease ])
    end

    def test_a_far_apart_pair_is_left_untyped
      text = "Cytarabine, given in the long and detailed protocol of the trial, and also leukemia."
      assert_empty read(text, [ "Cytarabine", :chemical ], [ "leukemia", :disease ])
    end

    def test_a_control_is_never_the_subject
      assert_empty read("Placebo treats leukemia.", [ "Placebo", :chemical ], [ "leukemia", :disease ])
    end

    def test_domain_must_allow_the_pair
      # expressed_in(disease, disease) is not in ALLOW, so nothing is kept
      assert_empty read("Asthma expression in eczema.", [ "Asthma", :disease ], [ "eczema", :disease ])
    end

    def test_uses_the_real_domain_profile_by_default
      found = Extractor.new(domain.relations).triples("Cytarabine treats leukemia.",
                                                      mentions("Cytarabine treats leukemia.", [ "Cytarabine", :chemical ], [ "leukemia", :disease ]))
      assert_equal [ :treats ], found.map(&:predicate)
      # has_phenotype(chemical, disease) is not in the profile, so a chemical cohort reads nothing by that predicate
      assert HTM::Domain.allows?(:chemical, :treats, :disease)
      refute HTM::Domain.allows?(:chemical, :has_phenotype, :disease)
    end

    def test_each_entity_is_mentioned_once_even_when_repeated
      text = "Cytarabine treats leukemia; leukemia is a cancer."
      specs = [ [ "Cytarabine", :chemical ], [ "leukemia", :disease ], [ "leukemia", :disease ] ]
      found = extractor.triples(text, mentions_allowing_repeats(text, specs))
      assert_equal 1, found.size
      assert_equal :treats, found.first.predicate
    end

    private

    def the_surface(entity_id) = @surfaces.fetch(entity_id)

    # Mentions where the id is the surface's object_id; remember the surface text.
    def mentions(text, *specs)
      @surfaces ||= {}
      specs.map do |surface, type|
        id = surface.object_id
        @surfaces[id] = surface
        Extractor::Mention.new(entity_id: id, type: type.to_s, surface:, at: text.index(surface))
      end
    end

    # For the "mentioned twice" test: two mentions share one entity id.
    def mentions_allowing_repeats(text, specs)
      @surfaces ||= {}
      disease_id = "disease-leukemia".object_id
      specs.map do |surface, type|
        id = surface.downcase == "leukemia" ? disease_id : surface.object_id
        @surfaces[id] = surface
        Extractor::Mention.new(entity_id: id, type: type.to_s, surface:, at: text.index(surface))
      end
    end
  end

  # With mentions numbered from 1, and all that a relation is made of
  module Triples
    Extractor = Htmseek::Knowledge::Extractor
    Triple    = Extractor::Triple

    # @param specs [Array(String, String)] surface and type, the entity's id being its position from 1
    def triples(text, *specs, allows: ->(*) { true })
      mentions = specs.each_with_index.map { |(surface, type), i| Extractor::Mention.new(entity_id: i + 1, type:, surface:, at: text.index(surface)) }
      Extractor.new(domain.relations, allows:).triples(text, mentions)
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

  # The people studied, denials, and where in the text it was read
  module Studied
    include Htmseek::Knowledge

    Entity      = Data.define(:id, :name, :type, :article_ids)
    Proposition = Data.define(:id, :text, :article_id, :entity_ids)
    Topic       = Data.define(:id, :article_ids)

    World = Data.define(:entities, :propositions, :topics) do
      def entity(id) = entities.find { it.id == id }
      def proposition(id) = propositions.find { it.id == id }
    end

    # 1 and 2 meet in article 1, 2 and 3 in article 2; 1 and 3 never do
    def world(propositions: [], topics: [])
      entities = [ Entity.new(1, "alpha", "gene", [ 1 ]), Entity.new(2, "beta", "disease", [ 1, 2 ]), Entity.new(3, "gamma", "gene", [ 2 ]) ]
      World.new(entities:, propositions:, topics:)
    end

    def wording = domain.relations
    def corpus(**) = Corpus.new(world(**))
    def mention(id, surface, text, type = "disease") = Mention.new(entity_id: id, type:, surface:, at: text.index(surface))

    def pair(text, first, second, *types)
      Pair.new(text:, first: mention(1, first, text, types[0] || "disease"), second: mention(2, second, text, types[1] || "disease"))
    end

    def test_the_one_studied_comes_first_in_a_cohort
      assert_equal [ 1, 2 ], pair("Patients with trisomy had leukemia.", "trisomy", "leukemia").studied(wording.cohort).map(&:entity_id)
      assert_equal [ 2, 1 ], pair("Leukemia in trisomy patients.", "Leukemia", "trisomy").studied(wording.cohort).map(&:entity_id)
      assert_equal [ 1, 2 ], pair("Trisomy patients with leukemia.", "Trisomy", "leukemia").studied(wording.cohort).map(&:entity_id)
    end

    def test_no_cohort
      assert_nil pair("Trisomy and leukemia.", "Trisomy", "leukemia").studied(wording.cohort)
      assert_nil pair("DiGeorge and Down patients.", "DiGeorge", "Down").studied(wording.cohort)
      assert_nil pair("Patients with trisomy rather than leukemia.", "trisomy", "leukemia").studied(wording.cohort)
      assert_nil pair("Patients with trisomy had cytarabine.", "trisomy", "cytarabine", "disease", "chemical").studied(wording.cohort)
    end

    def test_negation_does_not_mind_capitals
      assert Rules.new(wording).negated?("did NOT treat")
      refute Rules.new(wording).negated?("treats")
    end

    def test_a_reading_keeps_where_it_was_read
      text    = "Cytarabine treats beta."
      dataset = world(propositions: [ Proposition.new(5, text, 9, [ 1, 2 ]) ])
      rows    = { 5 => [ { entity_id: 1, surface_text: "Cytarabine", start_offset: nil }, { entity_id: 2, surface_text: "beta", start_offset: 18 },
                         { entity_id: 77, surface_text: "treats", start_offset: 11 } ] }
      reading = Readings.new(dataset, rows, extractor: Extractor.new(wording, allows: ->(*) { true })).all.sole

      assert_equal [ 1, :treats, 2 ], reading.relation
      assert_equal({ proposition: 5, article: 9, text:, subject: { surface: "Cytarabine", at: 0 }, object: { surface: "beta", at: 18 }, negated: false },
                   reading.sentence(dataset))
    end
  end
end
