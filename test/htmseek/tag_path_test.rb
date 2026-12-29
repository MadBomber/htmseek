require "test_helper"

class TagPathTest < Minitest::Test
  FOLDED = {
    "a" => "a", "a/b" => "a:b", "Projekt/Größe" => "projekt:grosse", "STRAẞE" => "strasse", "Café au lait" => "cafe-au-lait",
    "Smørrebrød" => "smorrebrod", "Łódź" => "lodz", "Æsir/œuvre" => "aesir:oeuvre", "İstanbul/ılık" => "istanbul:ilik", "Þór" => "thor",
    "plan/2026_Q1" => "plan:2026-q1", "--a--b–c" => "a-b-c", "/a//b/ " => "a:b", "ﬁle ①" => "file-1", "m²" => "m2", "" => nil, "/" => nil, " " => nil
  }.freeze

  # Each loses something that tells it from others
  MARKED = [ "Задача-2026", "Отпуск-2026", "Проект 1", "1/日本", "a/日本/b", "a/中国/b", "日本", "中国", "🔥", "🔥hot", "hot🎉", "c++", "c#", "c+", "it's", "a´", "_", "a\u200Db", "a\0b" ].freeze

  def fold(text) = Htmseek::TagPath.fold(text)

  # What is one for everybody: case, how accents are put together, and what stands between words is not
  def same(text) = text.downcase.unicode_normalize(:nfc)

  def test_a_tag_as_it_is_written_becomes_a_path
    assert_equal FOLDED, FOLDED.to_h { |text, _| [ text, fold(text) ] }
  end

  def test_what_loses_a_letter_or_a_sign_gets_a_mark_and_stays_apart_from_all_others
    paths = MARKED.map { fold(it) }
    paths.each { assert_match(/(\A|:|-)u\h{10}(:|\z)/, it) }
    assert_equal MARKED.size, (paths + FOLDED.values.compact).uniq.size - FOLDED.values.compact.uniq.size
    assert_equal [ 2, "2026-u9456162d9d", "ucf2abf0c5b" ], [ Htmseek::TagPath.depth(fold("1/日本")), fold("Задача-2026"), fold("日本") ]
    assert_match(/\Aa:u\h{10}:b\z/, fold("a/日本/b"))
  end

  def test_large_letters_and_the_two_ways_to_write_an_accent_are_one
    assert_equal fold("Gr\u00F6\u00DFe"), fold("Gro\u0308\u00DFe")
    assert_equal fold("ЗАДАЧА 1"), fold("задача 1")
    assert_equal fold("\u0439"), fold("\u0438\u0306")
  end

  def test_what_comes_out_is_a_tag_of_htm_and_stays_as_it_is
    random = Random.new(20)
    signs  = [ *"a".."e", *"А".."Е", *%w[日 本 ß é 🔥 9 0 _ - – / : + # ' .], "e\u0301", "\u200D", " ", "\0", "u\h", "x" * 45 ]
    100_000.times do
      text = Array.new(random.rand(1..16)) { signs.sample(random:) }.join
      path = fold(text) or next
      flunk "#{text.inspect} => #{path.inspect}" unless path.match?(HTM::Models::Tag::TAG_FORMAT) && path.size <= Htmseek::TagPath::LONGEST && fold(path) == path
    end
  end

  def test_it_takes_any_bytes
    assert_nil fold(nil)
    assert_equal [ "grosse", "a:b", "a:b" ], [ "Größe".encode("ISO-8859-1"), "a/b".encode("UTF-16"), "a/b".encode("UTF-16LE") ].map { fold(it) }
    assert_equal fold("日本"), fold("日本".encode("Shift_JIS"))
    assert_equal fold("日本"), fold("日本".b)
    random = Random.new(3)
    [ "UTF-8", "BINARY", "UTF-16LE", "UTF-16", "UTF-7", "Shift_JIS", "EUC-JP" ].product((1..50).to_a).each do |encoding, size|
      path = fold(random.bytes(size).force_encoding(encoding))
      assert(path.nil? || path.match?(HTM::Models::Tag::TAG_FORMAT))
    end
  end

  def test_a_long_tag_is_cut_and_two_of_them_stay_apart
    long  = [ "x" * 5_000, "#{"x" * 5_000}y", "a/" * 40 + "b", "a/" * 40 + "c", ([ "word" * 14 ] * 9).join("/") + "/b", ([ "word" * 14 ] * 9).join("/") + "/c" ]
    paths = long.map { fold(it) }
    assert_equal [ long.size, true, true ], [ paths.uniq.size, paths.all? { it.size <= 400 }, paths.all? { Htmseek::TagPath.depth(it) <= 10 } ]
    assert(long.all? { Htmseek::TagPath.cut?(it) })
    assert(paths[2].start_with?("a:a:a:a:a:a:a:a:a:u"))
    assert_equal paths, paths.map { fold(it) }
    assert_equal [ false, false ], [ "a/b", "x" * 60 ].map { Htmseek::TagPath.cut?(it) }
  end

  def test_a_level_alone_is_cut_where_the_whole_path_would_have_room
    long = "x" * 61
    path = Htmseek::TagPath.fold("a/#{long}/b")

    assert_equal [ 3, true, "b" ], [ path.split(":").size, path.split(":")[1].size <= Htmseek::TagPath::LEVEL, path.split(":").last ]
    assert_match(/\Ax+-u\h{10}\z/, path.split(":")[1])
    assert_equal "a:#{"x" * 60}:b", Htmseek::TagPath.fold("a/#{"x" * 60}/b")
    refute_equal path, Htmseek::TagPath.fold("a/#{long}x/b")
  end

  def test_what_cannot_be_seen_is_no_tag_and_no_level
    [ "\u00A0", "\u3000", "\u200B", "\u0301", " \u200B\u00A0 ", "\u00A0/\u200B" ].each { assert_nil Htmseek::TagPath.fold(it), it.dump }

    assert_equal "a:b", Htmseek::TagPath.fold("a/\u200B/b")
    assert_equal [ %w[shade shade] ], Htmseek::TagPath.folded("\u200B\u00A0shade\u3000")
    refute Htmseek::TagPath.cut?("\u00A0")
  end

  def test_each_level_with_what_is_written_there
    assert_equal [ [ "projekt", "Projekt" ], [ "ucf2abf0c5b", "日本" ] ], Htmseek::TagPath.folded("Projekt/ 日本")
    assert_equal "a/b", Htmseek::TagPath.folded("a/" * 10 + "b").last.last
  end

  # A plugin has it without the application and without a database
  def test_a_plugin_can_ask_for_it_alone
    script = 'require "./lib/htmseek/plugin_api"; print Htmseek::TagPath.fold("Projekt/Größe"), defined?(Rails).inspect'
    assert_equal "projekt:grossenil", IO.popen([ RbConfig.ruby, "-Ku", "-e", script ], chdir: Rails.root.to_s, &:read)
  end
end
