require "test_helper"

class TagPathTest < Minitest::Test
  FOLDED = {
    "a" => "a", "a/b" => "a:b", "Projekt/Größe" => "projekt:grosse", "STRAẞE" => "strasse", "Café au lait" => "cafe-au-lait",
    "Smørrebrød" => "smorrebrod", "Łódź" => "lodz", "Æsir/œuvre" => "aesir:oeuvre", "İstanbul/ılık" => "istanbul:ilik", "Þór" => "thor",
    "plan/2026_Q1" => "plan:2026-q1", "--a--b--" => "a-b", "/a//b/" => "a:b", "ﬁle ①" => "file-1", "it's" => "it-s",
    "🔥hot" => "hot", "日本abc" => "abc", "a/日本" => "a", "a/日本/b" => "a", "日本/a" => nil, "日本" => nil, "🔥" => nil, "Москва" => nil, "" => nil, "/" => nil, "_" => nil
  }.freeze

  def fold(text) = Htmseek::TagPath.fold(text)

  def test_a_tag_as_it_is_written_becomes_a_path
    assert_equal FOLDED, FOLDED.to_h { |text, _| [ text, fold(text) ] }
  end

  def test_whatever_comes_out_is_a_tag_of_htm_and_stays_as_it_is
    FOLDED.values.compact.each do |path|
      assert_match HTM::Models::Tag::TAG_FORMAT, path
      assert_equal path, fold(path)
    end
  end

  def test_two_ways_to_write_an_accent_are_one
    assert_equal fold("Gr\u00F6\u00DFe"), fold("Gro\u0308\u00DFe")
  end

  def test_it_takes_what_is_no_text
    assert_nil fold(nil)
    assert_equal "ab", fold("a\xFFb")
  end

  def test_whether_a_level_was_lost
    lost = FOLDED.keys.reject { Htmseek::TagPath.folds_whole?(it) }
    assert_equal [ "a/日本", "a/日本/b", "日本/a", "日本", "🔥", "Москва", "", "/", "_" ], lost
  end

  # A plugin has it without the application and without a database
  def test_a_plugin_can_ask_for_it_alone
    script = 'require "./lib/htmseek/plugin_api"; print Htmseek::TagPath.fold("Projekt/Größe"), defined?(Rails).inspect'
    assert_equal "projekt:grossenil", IO.popen([ RbConfig.ruby, "-Ku", "-e", script ], chdir: Rails.root.to_s, &:read)
  end
end
