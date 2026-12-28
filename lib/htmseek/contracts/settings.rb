# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   settings_file - Pathname of config/settings.yml
    module Settings
      def section = Section.load(settings_file)

      def test_settings_have_defaults_that_fit
        cast = section.keys.map { |setting| setting.default.then { [ it, setting.cast(it) ] } }

        assert_empty cast.reject { |default, typed| default == typed }
        assert_empty section.problems
      end

      def test_settings_explain_every_key
        unexplained = section.keys.select { it.help.to_s.strip.empty? }

        assert_empty unexplained.map(&:key), "these have no help"
      end

      def test_settings_leave_to_the_core_what_it_adds
        assert_empty section.keys.map(&:key) & %w[when_changed when_deleted]
      end
    end
  end
end
