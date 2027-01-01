# frozen_string_literal: true

require_relative "http_case"

class HttpClientTest < Minitest::Test
  include HttpCase

  def get(client = self.client, address = A) = client.get(address, want)

  def test_it_says_what_it_is_and_nothing_of_who_runs_it
    asked = serve("/a", "hello").with(headers: { "User-Agent" => "web-page-reader/1.0", "Accept" => "text/html" })

    assert_equal "hello", get.body
    assert_requested asked
  end

  def test_a_setting_says_who_is_asking_in_requests_and_to_robots_txt
    serve("/robots.txt", "User-agent: gardener\nDisallow: /a")
    asked = serve("/b", "b").with(headers: { "User-Agent" => "Gardener/2" })
    given = ->(_, key) { key == "user_agent" ? " Gardener/2\r\nX: y".lines.first : false }
    gardener = Htmseek::Settings.stub(:get, given) { client }

    assert_raises(Htmseek::Skip) { gardener.get(A, want(robots: true)) }
    gardener.get("https://example.org/b", want(robots: true))
    assert_requested asked
  end

  def test_a_name_that_no_header_can_have_is_cleaned_and_an_empty_one_is_the_default
    { "a\r\nb/1" => "ab/1", "" => "web-page-reader/1.0", " \n" => "web-page-reader/1.0" }.each do |given, agent|
      Htmseek::Settings.stub(:get, given) { assert_equal agent, Htmseek::Http.agent }
    end
  end

  def test_what_an_answer_means
    { 404 => Htmseek::Gone, 410 => Htmseek::Gone, 429 => Htmseek::Unavailable, 403 => Refused, 304 => Refused, 500 => Trouble, 503 => Trouble }.each do |status, error|
      serve("/a", status:)

      assert_raises(error, status.to_s) { get }
    end
  end

  def test_how_long_a_server_wants_to_be_left_alone_goes_along
    serve("/a", status: 429, headers: { "Retry-After" => "7200" })
    assert_equal 7200, assert_raises(Htmseek::Unavailable) { get }.wait

    serve("/a", status: 503, headers: { "Retry-After" => "60" })
    one = client
    2.times { assert_equal 60, assert_raises(Trouble) { get(one) }.wait }
    assert_equal 60, assert_raises(Htmseek::Unavailable) { get(one) }.wait
  end

  def test_the_header_is_seconds_or_a_date_and_anything_else_says_nothing
    now = Time.utc(2026, 12, 31, 12)
    { "120" => 120, " 5 " => 5, "Thu, 31 Dec 2026 13:00:00 GMT" => 3600, "9" * 30 => 30 * 24 * 60 * 60,
      "0" => nil, "-5" => nil, "Thu, 31 Dec 2026 11:00:00 GMT" => nil, "soon" => nil, "" => nil, nil => nil }.each do |value, seconds|
      assert_equal [ seconds ], [ RetryAfter.seconds(value, now:) ], value.inspect
    end
  end

  def test_another_type_is_nothing_to_keep
    serve("/a", "%PDF", type: "application/pdf")

    assert_match(/of the type application\/pdf/, assert_raises(Htmseek::Skip) { get }.message)
  end

  # The message is kept with the reading, and the type is the server's word
  def test_a_type_without_end_is_not_told_whole
    serve("/a", "x", type: "#{"x" * 50_000}/y")

    assert_operator assert_raises(Htmseek::Skip) { get }.message.length, :<, 200
  end

  def test_a_type_with_letters_that_steer_a_terminal_is_told_without_them
    response = Struct.new(:code, :each_header).new("200", { "content-type" => "\e[2Jte\u0007xt/x\u00e9" }.each)
    message  = assert_raises(Htmseek::Skip) { want.take(A, response) }.message

    assert_match(/of the type \[2jtext\/x\z/, message)
  end

  def test_what_is_too_large_is_refused
    serve("/a", "a" * 101)

    assert_match(/too large/, assert_raises(Refused) { get }.message)
  end

  def test_one_trouble_is_the_address_s_three_in_a_row_are_the_servers
    stub_request(:get, A).to_timeout
    one = client

    2.times { assert_raises(Trouble) { get(one) } }
    assert_raises(Htmseek::Unavailable) { get(one) }
  end

  def test_an_answer_between_troubles_starts_the_count_again
    stub_request(:get, A).to_timeout.times(2).then.to_return(status: 404).then.to_timeout
    one = client

    [ Trouble, Trouble, Htmseek::Gone, Trouble ].each { |error| assert_raises(error) { get(one) } }
  end

  def test_the_troubles_of_one_server_are_not_those_of_another
    stub_request(:get, %r{\Ahttps://(?:one|two)\.example/}).to_timeout
    both = client

    2.times { %w[one two].each { |name| assert_raises(Trouble) { get(both, "https://#{name}.example/") } } }
  end

  # Redirects

  def test_redirects_on_the_same_server_are_followed_and_shown_first
    serve("/a", status: 301, headers: { "Location" => "/b" })
    serve("/b", "there")
    seen = []
    reply = client.get(A, want) { seen << it }

    assert_equal [ "https://example.org/b", "there", true ], [ reply.address, reply.body, reply.lasting? ]
    assert_equal [ "https://example.org/b" ], seen
  end

  def test_redirects_to_another_server_only_for_who_wants_them
    serve("/a", status: 302, headers: { "Location" => "https://www.example.org/a" })
    stub_request(:get, "https://www.example.org/a").to_return(body: "www", headers: { "Content-Type" => "text/html" })

    assert_match(/another server, https:\/\/www\.example\.org\/a/, assert_raises(Elsewhere) { get }.message)
    assert_equal "www", get(client(elsewhere: true)).body
  end

  def test_redirects_without_end_are_given_up
    turn = serve("/a", status: 302, headers: { "Location" => "/a" })

    assert_raises(Refused) { get }
    assert_requested turn, times: 6
  end

  def test_no_redirect_gives_up_encryption
    serve("/a", status: 302, headers: { "Location" => "http://example.org/a" })

    assert_match(/without encryption/, assert_raises(Refused) { get(client(elsewhere: true)) }.message)
  end

  def test_no_spelling_of_an_address_gets_past_a_rule
    serve("/robots.txt", "User-agent: *\nDisallow: /private")
    inside = stub_request(:get, %r{\Ahttps://example\.org/.*(?:private|%70rivate)}i)
    [ "/./private/x", "/a/../private/x", "/%70rivate/x", "/a/%2e%2E/private/x", "/private" ].each do |path|
      assert_raises(Htmseek::Skip, path) { client.get("https://example.org#{path}", want(robots: true)) }
    end
    [ "HTTPS://Example.org/private", "https://EXAMPLE.org:443/private" ].each { |address| assert_raises(Htmseek::Skip, address) { client.get(address, want(robots: true)) } }

    assert_not_requested inside
  end

  def test_capital_letters_give_up_neither_encryption_nor_the_server
    serve("/a", status: 302, headers: { "Location" => "http://example.org/a" })
    assert_match(/without encryption/, assert_raises(Refused) { get(client(elsewhere: true), "HTTPS://Example.org/a") }.message)
    stub_request(:get, "http://example.org/robots.txt").to_return(status: 404)
    stub_request(:get, "http://example.org/a").to_return(body: "a", headers: { "Content-Type" => "text/html" })

    assert_equal "http://example.org/a", client.get("HTTP://EXAMPLE.org/a", want(robots: true)).address
    assert_same(*client.then { |one| [ one.robots("HTTP://EXAMPLE.org/a"), one.robots("http://example.org") ] })
  end

  def test_a_redirect_is_spelled_the_same_way_whoever_follows_it
    serve("/robots.txt", "User-agent: *\nDisallow: /private")
    serve("/a", status: 302, headers: { "Location" => "/x" })
    odd = client(spelling: ->(_, _) { "HTTPS://example.org/./%70rivate" })

    assert_raises(Htmseek::Skip) { odd.get(A, want(robots: true)) }
  end

  # Forms

  def test_a_form_is_sent_and_no_redirect_followed
    sent = stub_request(:post, A).with(body: { "id" => "1,2" }).to_return(body: "got it", headers: { "Content-Type" => "text/html" })

    assert_equal "got it", client.post(A, { id: "1,2" }, want).body
    assert_requested sent
    stub_request(:post, A).to_return(status: 307, headers: { "Location" => "/b" })
    assert_raises(Refused) { client.post(A, { id: 1 }, want) }
  end

  # What was read before

  def test_what_is_as_it_was_is_not_sent_again
    serve("/a", "hello", headers: { "ETag" => '"v1"', "Last-Modified" => "Mon, 05 Jan 2026 10:00:00 GMT" })
    note  = get.note
    again = stub_request(:get, A).with(headers: { "If-None-Match" => '"v1"', "If-Modified-Since" => "Mon, 05 Jan 2026 10:00:00 GMT" }).to_return(status: 304)

    assert_empty Htmseek::Note.problems(note)
    assert_equal Htmseek::UNCHANGED, client.get(A, want, note:)
    assert_requested again
  end

  def test_a_note_is_told_only_to_the_address_it_is_of
    serve("/a", status: 302, headers: { "Location" => "/b" })
    asked = stub_request(:get, "https://example.org/b").with(headers: { "If-None-Match" => '"v1"' }).to_return(status: 304)

    assert_equal Htmseek::UNCHANGED, client.get(A, want, note: { "address" => "https://example.org/b", "etag" => '"v1"' })
    assert_requested asked
    assert_requested(:get, A) { |request| !request.headers.key?("If-None-Match") }
  end

  def test_notes_that_are_none
    serve("/a", "hello")
    assert_nil get.note
    serve("/a", "hello", headers: { "ETag" => "x" * 3_000 })
    assert_nil get.note
    [ "text", { "address" => A }, { "address" => A, "etag" => 5 } ].each { assert_equal "hello", client.get(A, want, note: it).body }
  end

  # robots.txt

  def test_robots_txt_is_asked_only_by_who_wants_it_and_once
    rules = serve("/robots.txt", "User-agent: *\nDisallow: /a")
    serve("/a", "hello")
    serve("/b", status: 302, headers: { "Location" => "/a" })
    one = client

    assert_equal "hello", get(one).body
    assert_not_requested rules
    [ A, "https://example.org/b" ].each { |address| assert_raises(Htmseek::Skip, address) { one.get(address, want(robots: true)) } }
    assert_requested rules, times: 1
    assert_requested :get, A, times: 1
  end

  def test_a_robots_txt_that_cannot_be_read_now_makes_the_server_unavailable
    { 500 => true, 429 => true, 404 => false, 403 => false }.each do |status, stops|
      serve("/robots.txt", status:)
      serve("/a", "hello")
      ask = -> { client.get(A, want(robots: true)) }

      stops ? assert_raises(Htmseek::Unavailable, status.to_s, &ask) : assert_equal("hello", ask.call.body)
    end
  end

  def test_the_wait_that_robots_txt_asks_for
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 9")
    slow = client(pause: 2)
    slow.robots(A)
    assert_in_delta 9, slow.pace(A).pause
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 61")

    assert_match(/more than 60 seconds/, assert_raises(Htmseek::Unavailable) { client.robots(A) }.message)
  end
end
