# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   vocabularies - Array of Htmseek::Vocabulary
    #   terms        - Array of Htmseek::Term that its documents bring; none when they bring none
    module Vocabulary
      NAME = /\A[a-z][a-z0-9_]*\z/

      def test_vocabularies_are_named_once_and_say_what_a_term_is
        names = vocabularies.map(&:name)

        assert_empty names.grep_v(NAME), "these names are not lower case letters, digits and _"
        assert_equal names.uniq, names
        assert_empty vocabularies.select { [ it.title, it.item ].any? { |text| text.to_s.strip.empty? } }.map(&:name), "these have no title, or no word for one term"
      end

      def test_vocabularies_explain_a_code_where_the_address_has_it
        assert_empty vocabularies.reject { it.address.nil? || it.address.include?("%s") }.map(&:name), "these have an address without %s"
      end

      def test_vocabularies_keep_their_tags_apart
        prefixes = vocabularies.filter_map(&:prefix)

        assert_empty prefixes.grep_v(Htmseek::Vocabulary::PREFIX), "these prefixes cannot begin a tag"
        assert_equal prefixes.uniq, prefixes
      end

      def test_vocabularies_are_open_only_with_a_prefix
        assert_empty vocabularies.flat_map { |one| one.problems.map { "#{one.name} #{it}" } }
      end

      def test_vocabularies_have_terms_with_a_code_and_a_name
        names = vocabularies.map(&:name)

        assert_empty terms.reject { names.include?(it.vocabulary) }.map(&:vocabulary).uniq, "nobody declared these"
        assert_empty terms.reject { |term| [ term.code, term.name ].all? { it.is_a?(String) && !it.strip.empty? } }, "these have no code, or no name"
      end
    end
  end
end
