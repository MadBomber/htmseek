# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   theme - a Theme
    module Theme
      def test_theme_has_every_colour_as_a_hex_value = assert_empty(theme.value_problems)

      def test_theme_can_be_read = assert_empty(theme.contrast_problems)

      def test_theme_writes_every_colour_into_the_style_sheet
        sheet   = theme.css
        written = sheet.scan(/--([a-z0-9-]+):/).flatten

        assert_equal (Htmseek::Theme::TOKENS + (1..Htmseek::Theme::PALETTE).map { "c#{it}" }).sort, written.sort
        assert_includes sheet, %([data-theme="#{theme.name}"])
      end
    end
  end
end
