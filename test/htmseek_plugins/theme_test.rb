# frozen_string_literal: true

require_relative "plugin_helper"

class ContrastTest < Minitest::Test
  def test_the_ends_of_the_scale
    assert_in_delta 21.0, Htmseek::Contrast.ratio("#000000", "#ffffff"), 0.001
    assert_in_delta 1.0, Htmseek::Contrast.ratio("#338ced", "#338CED"), 0.001
  end

  def test_the_order_does_not_matter_and_grey_is_as_published
    assert_in_delta 4.54, Htmseek::Contrast.ratio("#767676", "#ffffff"), 0.01
    assert_equal Htmseek::Contrast.ratio("#767676", "#ffffff"), Htmseek::Contrast.ratio("#ffffff", "#767676")
  end
end

class ThemeTest < Minitest::Test
  DARK = Htmseek::Core::DARK

  def test_the_block_of_a_theme
    lines = DARK.css.lines(chomp: true)

    assert_equal [ '[data-theme="dark"] {', "  color-scheme: dark;", "  --field: #070b13;" ], lines.first(3)
    assert_equal [ "  --c8: #eb6263;", "}" ], lines.last(2)
  end

  def test_a_sheet_has_a_block_for_each
    assert_equal %w[light dark], Htmseek::Theme.css(Htmseek::Core::THEMES).scan(/data-theme="(\w+)"/).flatten
  end

  def test_no_style_sheet_is_written_from_what_is_no_name_or_no_colour
    [ { name: "a\"] {} body" }, { tokens: DARK.tokens.merge("ink" => "red; } body {") } ].each do |wrong|
      assert_raises(Htmseek::PluginError) { DARK.with(**wrong).css }
    end
  end

  def test_missing_and_unknown_colour_names
    assert_equal [ "has no value for ink", "has the unknown colour name article" ],
                 DARK.with(tokens: DARK.tokens.except("ink").merge("article" => "#000000")).problems
  end

  def test_values_that_are_no_colour
    assert_equal [ 'ink is "white", not a colour such as #1f74d1' ], DARK.with(tokens: DARK.tokens.merge("ink" => "white")).problems
    assert_equal 1, DARK.with(tokens: DARK.tokens.merge("ink" => "#ffffff; } body {")).problems.size
  end

  def test_a_palette_of_eight_different_colours
    assert_equal [ "palette must be 8 different colours" ], DARK.with(palette: DARK.palette.first(7)).problems
    assert_equal [ "palette must be 8 different colours" ], DARK.with(palette: DARK.palette.first(7) + [ DARK.palette.first.upcase ]).problems
  end

  def test_colours_that_cannot_be_told_from_what_is_behind_them
    faint = DARK.with(tokens: DARK.tokens.merge("ink" => "#24324a"), palette: [ "#111a2a", *DARK.palette.drop(1) ])

    assert_match(/\Aink on field has a contrast of 1\.\d+, less than 4\.5\z/, faint.problems.first)
    assert_match(/\Ac1 on panel/, faint.problems.last)
  end

  def test_a_name_and_a_scheme
    assert_equal 3, DARK.with(name: 'a"]', title: "", scheme: :blue).problems.size
  end
end
