# frozen_string_literal: true

require_relative "http_case"
require "openssl"

# What a server may do to a connection
class HttpRealAnswersTest < Minitest::Test
  include HttpCase::RealServers

  # @yieldreturn [Object] what is asked while a server gives this answer
  def ask(answer, tls: nil, **how)
    with_names("wiki.example" => [ "127.0.0.1" ]) do
      with_this_computer do
        server("127.0.0.1", ->(connection) { answer.respond_to?(:call) ? answer.call(connection) : connection.write(answer) }, tls:) do |port, _|
          client(**how).get("http#{"s" if tls}://wiki.example:#{port}/", want)
        end
      end
    end
  end

  def page(*headers, body: "ferns") = [ "HTTP/1.1 200 OK", "Content-Type: text/html", *headers, "", body ].join("\r\n")

  # No test here measures a time, which a busy computer stretches. What is asked would end in another way without the limit:
  # the dripping server's page would be read, and the redirects would be "without end"

  def test_a_server_that_sends_a_byte_now_and_then_has_one_time_for_all
    drip = ->(connection) { connection.write(page(body: "")) && 100.times { connection.write("a") && sleep(0.05) } }

    assert_match(/took too long|expired/, assert_raises(Trouble) { ask(drip, longest: 0.3) }.message)
  end

  def test_a_chain_of_redirects_has_one_time_for_all
    slow = ->(connection) { sleep(0.2) && connection.write("HTTP/1.1 302 Found\r\nLocation: /\r\nContent-Length: 0\r\n\r\n") }

    assert_match(/took too long|expired/, assert_raises(Trouble) { ask(slow, longest: 0.3) }.message)
  end

  def test_a_body_that_ends_too_early_is_not_the_whole_page
    assert_equal "ferns", ask(page("Content-Length: 5")).body
    assert_equal "ferns", ask(page("Connection: close")).body
    assert_raises(Trouble) { ask(page("Content-Length: 50")) }
  end

  def test_a_header_with_a_line_end_in_it_is_trouble
    assert_raises(Trouble) { ask(page("X-Odd: a\rb", "Content-Length: 5")) }
  end

  def test_only_what_can_be_unpacked_is_read
    [ "gzip", "X-GZIP" ].each do |name|
      packed = Zlib.gzip("ferns")

      assert_equal "ferns", ask(page("Content-Encoding: #{name}", "Content-Length: #{packed.bytesize}", body: packed.b)).body
    end
    [ "br", "zstd", "gzip, gzip" ].each { |name| assert_match(/packed/, assert_raises(Refused, name) { ask(page("Content-Encoding: #{name}", "Content-Length: 5")) }.message) }
  end

  # net-http 0.11.1 and later end these (the Gemfile asks for it); before, all the headers together had no limit
  def test_headers_without_end_are_trouble
    lines = ->(connection) { connection.write("HTTP/1.1 200 OK\r\n") && loop { connection.write("X-A: #{"a" * 1_000}\r\n") } }
    line  = ->(connection) { connection.write("HTTP/1.1 200 OK\r\nX-A: ") && loop { connection.write("a" * 65_536) } }

    [ lines, line ].each { |answer| assert_match(/too large|too long/, assert_raises(Trouble) { ask(answer) }.message) }
  end

  # The core gives a reading only so long, and ends list and fetch from outside (Reading::Budget)
  def test_a_time_limit_from_outside_ends_a_request_and_leaves_nothing_open
    closed = Queue.new
    slow   = ->(connection) { connection.write(page("Content-Length: 500", body: "fe")) && closed << connection.read(1) }
    error  = assert_raises(Timeout::Error) { Timeout.timeout(0.3, nil, "the reading's own") { ask(slow) } }

    assert_equal "the reading's own", error.message, "it is not taken for the client's own trouble"
    assert_nil Timeout.timeout(5) { closed.pop }, "the server saw the connection closed"
    assert_equal "ferns", ask(page("Content-Length: 5")).body
  end

  # A server that takes the connection and never greets
  # @yieldparam address [String] of it
  # @return [Boolean] whether the server saw its one connection closed, without the help of the garbage collector
  def closed_after_silence
    silent = TCPServer.new("127.0.0.1", 0)
    GC.disable
    with_names("wiki.example" => [ "127.0.0.1" ]) { with_this_computer { yield "https://wiki.example:#{silent.addr[1]}/" } }
    connection = silent.accept
    nil while (got = connection.wait_readable(10)) && connection.read_nonblock(4_096, exception: false)
    !got.nil?
  ensure
    GC.enable
    [ connection, silent ].compact.each(&:close)
  end

  def test_a_time_limit_during_the_greeting_leaves_no_socket_open
    assert closed_after_silence { |address| assert_raises(Trouble) { client(longest: 0.3).get(address, want) } }, "the client's own limit"
    assert closed_after_silence { |address| assert_raises(Trouble) { client(quiet: 0.3).get(address, want) } }, "the limit for connecting"
    assert closed_after_silence { |address| assert_raises(Timeout::Error) { Timeout.timeout(0.3, nil, "") { client.get(address, want) } } }, "the reading's own"
  end

  # Certificates

  def certificate(name, key, issuer: nil, issuer_key: key, authority: false)
    made = OpenSSL::X509::Certificate.new
    made.version    = 2
    made.serial     = rand(1..1_000_000)
    made.subject    = OpenSSL::X509::Name.new([ [ "CN", name ] ])
    made.issuer     = issuer ? issuer.subject : made.subject
    made.public_key = key
    made.not_before = Time.now - 60
    made.not_after  = Time.now + 600
    add = OpenSSL::X509::ExtensionFactory.new(issuer || made, made)
    made.add_extension(add.create_extension("basicConstraints", authority ? "CA:TRUE" : "CA:FALSE", true))
    made.add_extension(add.create_extension("subjectAltName", "DNS:#{name}")) unless authority
    made.sign(issuer_key, "SHA256")
  end

  def tls(cert, key) = OpenSSL::SSL::SSLContext.new.tap { it.add_certificate(cert, key) }

  def test_a_server_must_have_a_certificate_for_its_name_from_somebody_who_is_trusted
    key, own = Array.new(2) { OpenSSL::PKey::EC.generate("prime256v1") }
    authority = certificate("Made up for a test", own, authority: true)
    OpenSSL::SSL::SSLContext::DEFAULT_CERT_STORE.add_cert(authority) # of this process only; its key is gone with the test
    signed = ->(name) { tls(certificate(name, key, issuer: authority, issuer_key: own), key) }
    answer = page("Content-Length: 5")

    named  = []
    mine   = signed.call("wiki.example").tap { |context| context.servername_cb = ->((_, name)) { (named << name) && nil } }

    assert_equal "ferns", ask(answer, tls: mine).body
    assert_equal [ "wiki.example" ], named, "a server of many names is told which one, though its number is connected to"
    assert_match(/certificate|hostname/i, assert_raises(Trouble) { ask(answer, tls: signed.call("other.example")) }.message)
    assert_match(/certificate/i, assert_raises(Trouble) { ask(answer, tls: tls(certificate("wiki.example", key), key)) }.message)
  end
end
