# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   domain - a Domain
    #
    # HTM must be loaded; its database is not used.
    module Domain
      COLOUR = /#(?:\h{3}|\h{6}|\h{8})\b|\b(?:rgb|hsl)a?\(/i

      # @return [HTM::Domain::Active] the domain's profiles as HTM reads them
      def profile = HTM::Domain.merged(domain.profiles, path: domain.profile_dir&.to_s)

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

      def test_domain_gives_each_place_in_the_palette_once
        assert_empty domain.problems
      end

      def test_domain_reads_only_relations_of_its_profile
        cues, *patterns, reversed = domain.relations.to_h.values_at(:cues, :cohort, :skip_subject, :reversed)

        assert_empty (cues.keys + reversed).map(&:to_s) - profile.predicates.map(&:name)
        assert (cues.values + patterns.compact).all?(Regexp)
      end

      def test_domain_asks_only_for_kinds_of_its_profile
        domain.questions.each do |question|
          assert_instance_of Regexp, question.pattern
          assert_includes question.text, "%s"
          assert_empty [ question.asks, question.answers ] - profile.type_names
        end
      end

      def test_domain_has_words_for_pages_and_robots
        wording = domain.wording

        assert [ wording.reader, wording.documents, wording.mentions ].all? { it.is_a?(String) && !it.empty? }
        assert wording.examples.all?(String)
      end

      def test_domain_names_no_colour
        refute_match COLOUR, domain.inspect
        domain.files.each { |file| refute_match COLOUR, file.read, "#{file} names a colour" }
      end
    end
  end
end
