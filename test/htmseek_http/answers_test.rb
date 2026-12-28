# frozen_string_literal: true

require_relative "http_case"

# What a server may answer that is odd or hostile, read as Net::HTTP reads it, but from a String
class HttpAnswersTest < Minitest::Test
  include HttpCase

  # @param raw [String] an answer as it comes over the wire
  # @return [Reply]
  def take(raw, want = Want.new(largest: 1_000))
    socket   = Net::BufferedIO.new(StringIO.new(raw.b))
    response = Net::HTTPResponse.read_new(socket)
    response.decode_content = true
    response.reading_body(socket, true) { return want.take(A, response) }
  end

  def answer(body, *headers) = [ "HTTP/1.1 200 OK", "Content-Length: #{body.bytesize}", *headers, "", "" ].join("\r\n").b + body.b

  # An answer that comes in parts, and counts those that were taken
  def in_parts(part, count)
    taken = 0
    body  = ->(&block) { count.times { (taken += 1) && block.call(part) } }
    response = Object.new
    response.define_singleton_method(:code) { "200" }
    response.define_singleton_method(:each_header) { {}.each }
    response.define_singleton_method(:read_body) { |&block| body.call(&block) }
    [ response, -> { taken } ]
  end

  def test_reading_stops_as_soon_as_it_is_too_much
    response, taken = in_parts("a" * 100, 1_000)
    assert_raises(Refused) { Want.new(largest: 250).take(A, response) }
    assert_equal 3, taken.call
    response, taken = in_parts("a" * 100, 1_000)

    assert_equal 250, Want.new(largest: 250, cut: true).take(A, response).body.bytesize
    assert_equal 3, taken.call
  end

  def test_the_size_is_that_of_the_unpacked_page
    packed = Zlib.gzip("a" * 1_000_000)

    assert_operator packed.bytesize, :<, 2_000
    assert_match(/too large/, assert_raises(Refused) { take(answer(packed, "Content-Encoding: gzip"), Want.new(largest: 5_000)) }.message)
  end

  def test_a_length_that_is_none_is_trouble
    assert_raises(Net::HTTPHeaderSyntaxError) { take("HTTP/1.1 200 OK\r\nContent-Length: many\r\n\r\nhello") }
    stub_request(:get, A).to_raise(Net::HTTPHeaderSyntaxError)

    assert_raises(Trouble) { client.get(A, want) }
  end

  def test_headers_in_odd_letters
    headers = take(answer("<p>Text.</p>", "X-Robots-Tag: \xFF n\xF6index", "Content-Type: text/html; charset=utf-8").b).headers

    assert(headers.values.all? { it.valid_encoding? && it.encoding == Encoding::UTF_8 })
  end

  def test_a_failure_in_odd_letters_can_be_told
    stub_request(:get, A).to_raise(Net::HTTPBadResponse.new("wrong status line: \"\xFF\xD8\"".b))

    assert_predicate assert_raises(Trouble) { client.get(A, want) }.message, :valid_encoding?
  end

  def test_one_answer_has_a_time_from_its_first_byte_to_its_last
    slow = client(longest: 0.05)
    stub_request(:get, A).to_return { sleep(1) && {} }
    before = Pace.now

    assert_raises(Trouble) { slow.get(A, want) }
    assert_operator Pace.now - before, :<, 0.8
  end
end
