# frozen_string_literal: true

require_relative "http_case"

class HttpAddressTest < Minitest::Test
  Address = Htmseek::Http::Address

  def test_one_spelling_that_keeps_scheme_port_and_query
    { "HTTP://Example.ORG" => "http://example.org/", "https://example.org:443/a?b=%c3%a9#c" => "https://example.org/a?b=%C3%A9",
      "http://example.org:8080/a/../é" => "http://example.org:8080/%C3%A9", "http://[::1]:80/" => "http://[::1]/" }.each { |given, tidy| assert_equal tidy, Address.tidy(given) }
    assert_equal "https://example.org/b?x=1", Address.tidy("b?x=1", "https://example.org/a")
    [ "ftp://example.org/", "https://me:secret@example.org/", "mailto:a@example.org", "https://[broken", nil ].each { assert_nil Address.tidy(it), it.inspect }
  end

  def test_parts_of_an_address
    address = "https://example.org:8443/a/b?c=d"

    assert_equal [ "example.org:8443", "https://example.org:8443", "/a/b?c=d" ], %i[server root rest].map { Address.public_send(it, address) }
  end

  def test_what_a_message_shows
    { "https://me:secret@example.org/a" => "https://example.org/a", "//me@example.org/" => "//example.org/", "HTTPS://me:pa/ss@example.org/a" => "HTTPS://example.org/a",
      "https://example.org/a?id=3&code=abc" => "https://example.org/a", "https://example.org/a#access_token=abc" => "https://example.org/a",
      "https://example.org/a@b" => "https://example.org/a@b" }.each { |given, shown| assert_equal shown, Address.shown(given) }
    assert_equal 300, Address.shown("https://example.org/#{"a" * 5_000}").length
  end
end

class HttpSecretsTest < Minitest::Test
  include HttpCase

  SECRET = "hush123"

  def told_by(error, &) = assert_raises(error, &).message

  def test_no_message_has_a_secret_of_the_address
    address = "https://example.org/a?code=#{SECRET}&jwt=#{SECRET}"
    told    = [ told_by(Refused) { client.get("https://me:#{SECRET}@example.org/", want) } ]
    { { status: 404 } => Htmseek::Gone, { status: 429 } => Htmseek::Unavailable, { status: 403 } => Refused, { status: 500 } => Trouble,
      { body: "a" * 101, headers: { "Content-Type" => "text/html" } } => Refused, { body: "", headers: { "Content-Type" => "image/png" } } => Htmseek::Skip,
      { status: 302, headers: { "Location" => "https://me:#{SECRET}@example.org/" } } => Refused,
      { status: 302, headers: { "Location" => "https://else.example/#access_token=#{SECRET}" } } => Elsewhere }.each do |answer, error|
      stub_request(:get, address).to_return(**answer)
      told << told_by(error) { client.get(address, want) }
    end
    stub_request(:get, address).to_timeout
    told << told_by(Trouble) { client.get(address, want) }

    assert_equal 10, told.size
    told.each { refute_includes it, SECRET }
  end
end
