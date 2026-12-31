# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# A text that is written in Markdown: as a line of letters, and what the drawer makes of it
class HtmseekMarkdownTest < Minitest::Test
  OPEN, CLOSE = Htmseek::Markdown::KEPT.chars

  def plain(text) = Htmseek::Markdown.plain(text)

  def test_the_signs_go_and_the_words_stay
    assert_equal "Ferns\nThey like deep shade and code.", plain("## Ferns\nThey like **deep** _shade_ and `code`.")
    assert_equal "said so\nand again", plain("> said so\n> > and again")
    assert_equal "See the site for more", plain("See [the site](https://example.org/a_b) for ![more](x.png)")
    assert_equal "\nputs 1\n", plain("```ruby\nputs 1\n```")
    assert_equal "a script and more", plain("[a script](javascript:alert(1)) and more")
  end

  def test_a_passage_that_begins_in_the_middle_loses_them_too
    assert_equal "…of it.\nShade #{OPEN}ferns#{CLOSE} like", plain("…of it.\n## Shade **#{OPEN}ferns#{CLOSE}** like")
    assert_equal "… Shade #{OPEN}ferns#{CLOSE}", plain("… ## Shade **#{OPEN}ferns#{CLOSE}**")
    assert_equal "#{OPEN}Ferns#{CLOSE} here", plain("#{OPEN}### Ferns#{CLOSE} here".sub("#{OPEN}### ", "### #{OPEN}"))
    assert_equal "#{OPEN}Ferns#{CLOSE}", plain("#{OPEN}# Ferns#{CLOSE}")
  end

  def test_what_was_found_inside_an_address_is_still_marked
    assert_equal "the site#{OPEN}#{CLOSE}", plain("[the site](https://#{OPEN}example#{CLOSE}.org)")
  end

  def test_what_is_no_sign_stays
    [ "snake_case_name", "2 * 3 * 4", "C# is a language", "issue #12", "see issue # 5", "of it. ## Shade", "a_b and c_d", "<script>alert(1)</script>", "- an item", "1. first" ].each do |text|
      assert_equal text, plain(text)
    end
  end

  Fake = Struct.new(:formats) do
    def source(kind) = formats[kind]&.then { |format| Struct.new(:about).new(Struct.new(:format).new(format)) }
  end

  def test_a_kind_of_source_says_how_its_texts_are_written
    registry = Fake.new({ "notes" => :markdown, "feed" => :plain })

    assert Htmseek::Markdown.written?("notes", registry)
    refute Htmseek::Markdown.written?("feed", registry)
    refute Htmseek::Markdown.written?("gone", registry), "a plugin that is not installed"
  end

  def test_the_scripts
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)

    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "markdown_test.mjs"))

    assert_predicate status, :success?, output
  end
end
