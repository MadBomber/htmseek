# frozen_string_literal: true

require_relative "http_case"

class HttpRobotsTest < Minitest::Test
  def robots(text) = Htmseek::Http::Robots.new(text, agent: "web-page-reader")

  def at(path) = "https://example.org#{path}"

  def test_nothing_said_allows_everything
    assert robots("").allowed?(at("/a"))
    assert robots("User-agent: *\nDisallow:\n").allowed?(at("/a"))
  end

  def test_the_longest_rule_counts_and_allow_wins_a_tie
    rules = robots("User-agent: *\nDisallow: /a\nAllow: /a/b\nDisallow: /c\nAllow: /c")

    refute rules.allowed?(at("/a/x"))
    assert rules.allowed?(at("/a/b/c"))
    assert rules.allowed?(at("/c"))
  end

  def test_stars_and_the_end
    rules = robots("User-agent: *\nDisallow: /*?s=\nDisallow: /*.php$")

    refute rules.allowed?(at("/find?s=fern"))
    refute rules.allowed?(at("/a.php"))
    assert rules.allowed?(at("/a.php/b"))
  end

  def test_the_group_with_its_own_name_counts_alone
    rules = robots("User-agent: *\nDisallow: /\n\nUser-agent: other\nUser-agent: Web-Page-Reader\nDisallow: /private # keep out\nCrawl-delay: 7")

    assert rules.allowed?(at("/a"))
    refute rules.allowed?(at("/private/a"))
    assert_in_delta 7.0, rules.delay
  end

  def test_sitemaps_are_named_outside_of_groups
    rules = robots("Sitemap: https://example.org/s.xml\r\nUser-agent: *\r\nDisallow: /x\r\n")

    assert_equal [ "https://example.org/s.xml" ], rules.sitemaps
    refute rules.allowed?(at("/x"))
  end

  def test_one_path_has_one_spelling_in_rules_and_addresses
    rules = robots("User-agent: *\nDisallow: /é\nDisallow: /%c3%bc\nDisallow: /private\nDisallow: /x/./y\nDisallow: /.")
    tidy  = ->(path) { Htmseek::Http::Address.tidy(at(path)) }

    [ "/%C3%A9", "/%c3%a9/a", "/ü", "/a/../private/x", "/%70rivate", "/x/y", "/.git" ].each { |path| refute rules.allowed?(tidy.call(path)), path }
    assert rules.allowed?(tidy.call("/a"))
  end

  def test_its_name_may_have_a_version
    refute robots("User-agent: web-page-reader/1.0\nDisallow: /a").allowed?(at("/a"))
  end

  def test_parts_in_their_order
    { "/a*b*c" => { "/abc" => true, "/a-b-c-d" => true, "/acb" => false }, "/a*b$" => { "/ab" => true, "/abb" => true, "/ab/" => false, "/a" => false },
      "/no*on$" => { "/non" => false, "/noon" => true }, "/a$" => { "/a" => true, "/a/" => false }, "/**a" => { "/xa" => true }, "*$" => { "/x" => true } }.each do |rule, paths|
      paths.each { |path, fits| assert_equal fits, !robots("User-agent: *\nDisallow: #{rule}").allowed?(at(path)), "#{rule} #{path}" }
    end
  end

  def test_a_rule_that_is_too_much_forbids_what_begins_like_it_and_allows_nothing
    [ "/x#{"*a" * 11}", "/x#{"a" * 2_000}" ].each do |long|
      refute robots("User-agent: *\nDisallow: #{long}").allowed?(at("/x#{"a" * 3_000}"))
      assert robots("User-agent: *\nDisallow: #{long}").allowed?(at("/b"))
      refute robots("User-agent: *\nDisallow: /x\nAllow: #{long}").allowed?(at("/x#{"a" * 3_000}"))
    end
  end

  # Hostile ones

  # Each takes 0.2 s or less of its thread alone; the bound is for work that grows faster than the rules, with room for a busy computer
  def test_none_takes_long
    path  = "/#{"a" * 1_990}"
    names = "User-agent: *\n"
    { "one with 200,000 stars" => "#{names}Disallow: /#{"*a" * 200_000}b", "many with stars" => names + "Disallow: /#{"*aaaa" * 10}b\n" * 1_000,
      "many long ones" => names + "Disallow: /*#{"a" * 480}b\n" * 1_000, "many names" => "User-agent: a\n" * 34_000 }.each do |what, text|
      clock  = -> { Process.clock_gettime(Process::CLOCK_THREAD_CPUTIME_ID) }
      before = clock.call
      rules  = robots(text)
      20.times { rules.allowed?(at(path)) }

      assert_operator clock.call - before, :<, 10, what
    end
  end
end

class HttpManyRulesTest < Minitest::Test
  include HttpCase

  def test_a_server_with_too_many_rules_is_not_read
    serve("/robots.txt", "User-agent: *\n" + "Disallow: /a\n" * 1_001, type: "text/plain")
    assert_match(/more than 1000 rules/, assert_raises(Htmseek::Unavailable) { client.robots(A) }.message)
    serve("/robots.txt", "User-agent: other\n" + "Disallow: /a\n" * 1_001 + "User-agent: *\n" + "Disallow: /a\n" * 1_000, type: "text/plain")

    refute client.robots(A).allowed?(A)
  end
end
