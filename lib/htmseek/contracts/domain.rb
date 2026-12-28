# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   domain  - a Domain
    #   domains - every Domain whose plugin may bring one of its profiles; the registry's unless given
    #
    # HTM must be loaded; its database is not used.
    module Domain
      COLOUR = /#(?:\h{3}|\h{6}|\h{8})\b|\b(?:rgb|hsl)a?\(/i

      def domains = @domains ||= Htmseek.registry.domains

      # @return [HTM::Domain::Active] the domain's profiles as HTM reads them, from the folder of all plugins
      def profile
        folder = DomainFolder.build([ domain, *domains ], into: File.join(Dir.tmpdir, "htmseek-contracts"))
        HTM::Domain.merged(domain.profiles, path: folder.to_s)
      end

      def test_domain_has_a_name_and_profiles_that_htm_loads
        assert [ domain.name, domain.title ].all? { it.is_a?(String) && !it.empty? }
        refute_empty domain.profiles
        refute_empty profile.type_names
      end

      def test_domain_names_only_kinds_of_its_profile
        kinds = domain.kinds

        assert_empty kinds.map(&:type) - profile.type_names
        assert kinds.flat_map { [ it.label, it.plural ] }.none? { it.to_s.empty? }, "every kind needs its words"
      end

      def test_domain_has_usable_places_cues_and_questions
        assert_empty domain.problems
      end

      def test_domain_reads_only_relations_of_its_profile
        assert_empty domain.relations.predicates - profile.predicates.map(&:name)
      end

      def test_domain_asks_only_for_kinds_of_its_profile
        asked   = domain.questions.flat_map { [ it.asks, it.answers ] }
        offered = domain.offers.flat_map { [ it.of, it.beside ] } - %i[term topic]

        assert_empty asked + offered + [ *domain.relations.cohort&.kind ] - profile.type_names
      end

      def test_domain_briefs_its_robots_in_words
        said  = domain.briefing.to_h
        types = said[:types]
        words = [ *said.values_at(:text, :topic, :act), *said.values_at(:sought, :subjects, :named).flat_map(&:to_a), *types.to_a ].flatten

        assert words.all? { it.is_a?(String) && !it.empty? }
        assert_empty types.keys - domain.placed.map(&:type)
      end

      def test_domain_has_words_for_pages_and_robots
        wording = domain.wording

        assert wording.to_h.except(:examples).values.compact.all? { it.is_a?(String) && !it.empty? }
        assert [ wording.reader, wording.documents, wording.mentions ].all?, "these have no neutral form that is empty"
        assert wording.examples.all?(String)
      end

      def test_domain_names_no_colour
        refute_match COLOUR, domain.inspect
        domain.files.each { |file| refute_match COLOUR, file.read, "#{file} names a colour" }
      end
    end
  end
end
