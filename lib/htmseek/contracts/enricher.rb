# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   enricher    - a new one
    #   stored_list - Array of Stored it can work on, at least as many as its batch
    #   facets, vocabularies - those it may fill; the registry's unless given
    #
    # What it is handed at work are the settings of its plugin, so a test makes
    # it with those: Htmseek::Settings.section("pubmed").
    module Enricher
      include Declared

      def facets = Htmseek.registry.facets_for(kinds: stored_list.map(&:kind).uniq)

      # @return [Hash] what it answers for a batch of that size, without HTM
      def answers(size) = Contracts.without_memory { enricher.call(stored_list.first(size)) }

      # @return [Array<Enrichment>] what it found for a full batch
      def enrichments = answers(enricher.class.about.batch).values.grep(Enrichment)

      def test_enricher_says_all_about_itself
        about, again = Array.new(2) { enricher.class.about }

        assert_instance_of EnricherInfo, about
        assert_empty about.problems
        assert_equal about, again, "about must be the same every time"
      end

      def test_enricher_answers_one_document_and_a_full_batch
        batch = enricher.class.about.batch

        assert_operator stored_list.size, :>=, batch, "the contract needs a full batch"
        [ 1, batch ].each { |size| assert_empty answers(size).keys - stored_list.first(size).map(&:id), "it must answer only for what it was given" }
      end

      def test_enricher_answers_with_enrichments_or_later
        answered = answers(enricher.class.about.batch).values

        refute_empty answered, "the contract needs a document that it answers for"
        assert answered.all? { it == :later || it.is_a?(Enrichment) }, "an answer must be an Enrichment or :later"
      end

      def test_enricher_gives_plain_values
        answered = enrichments
        details  = answered.filter_map(&:details)

        assert answered.flat_map { [ *it.terms, *it.people ] }.all? { it.is_a?(Term) || it.is_a?(Person) }
        assert_equal details, JSON.parse(JSON.generate(details))
      end

      def test_enricher_fills_only_declared_facets_with_values_of_their_type
        assert_declared_facets enrichments.filter_map(&:facets)
      end

      def test_enricher_names_only_declared_vocabularies
        assert_declared_vocabularies enrichments.flat_map { it.terms.to_a }
      end

      def test_enricher_knows_whether_a_document_needs_it
        stored_list.each { |stored| assert_includes [ true, false ], Contracts.without_memory { enricher.needs?(stored) } }
      end
    end
  end
end
