# frozen_string_literal: true

require "minitest/autorun"
require "minitest/mock"
require "webmock/minitest"
require_relative "../../lib/htmseek/contracts"
require "htmseek/http/made_up"

WebMock.disable_net_connect!

# A made-up server https://example.org for the tests of the client. They need neither
# Rails nor a database, and run by themselves
module HttpCase
  A = "https://example.org/a"

  def self.included(test) = test.include(Htmseek::Http)

  def setup
    super
    Htmseek::Http::Pace.forget
  end

  def teardown
    WebMock.reset!
    super
  end

  def serve(path, body = nil, type: "text/html; charset=utf-8", headers: {}, **answer)
    stub_request(:get, "https://example.org#{path}").to_return(body: body.to_s, headers: { "Content-Type" => type }.merge(headers), **answer)
  end

  def want(**) = Htmseek::Http::Want.new(largest: 100, types: [ "text/html" ], **)

  def client(**) = Htmseek::Http::Client.new(**)

  # @param numbers [Hash{String => Array<String>}] server => its numbers
  # @yield with these names, and no others
  def with_names(numbers)
    asked = []
    look  = ->(host) { (asked << host) && numbers.fetch(host) { raise SocketError, "no such name" } }
    Htmseek::Http.stub(:names, -> { look }) { yield asked }
  end

  def with_intranet(open = true, &) = Htmseek::Http.stub(:intranet?, open, &)

  # Real sockets, as WebMock never opens one. They are on this computer, which the
  # client never asks: a test opens that for itself, by .with_this_computer
  module RealServers
    include HttpCase

    def self.included(test) = test.include(Htmseek::Http)

    def setup
      super
      WebMock.disable!
    end

    def teardown
      WebMock.enable!
      super
    end

    # @yield while 127.0.0.1 may be asked, and all else is as it was
    def with_this_computer(&)
      numbers = Htmseek::Http::Numbers
      real    = numbers.method(:open?)
      numbers.stub(:open?, ->(ip, intranet:) { ip == "127.0.0.1" || real.unbind.bind_call(numbers, ip, intranet:) }, &)
    end

    # @param tls [OpenSSL::SSL::SSLContext, nil]
    # @param heard [#<<, nil] gets every line of each request up to its body
    # @yieldparam port [Integer]
    # @yieldparam asked [Array<String>] the first line of each request
    def server(ip, answer, tls: nil, heard: [])
      asked  = []
      socket = TCPServer.new(ip, 0)
      thread = Thread.new do
        loop do
          Thread.new(socket.accept) do |plain|
            connection = tls ? OpenSSL::SSL::SSLSocket.new(plain, tls).tap(&:accept) : plain
            lines = [ connection.gets ]
            lines << connection.gets until lines.last.to_s.strip.empty?
            asked << lines.first
            lines[..-2].each { heard << it }
            answer.call(connection)
          rescue SystemCallError, IOError, OpenSSL::SSL::SSLError
            nil # the client went away
          ensure
            plain.close
          end
        end
      end
      yield socket.addr[1], asked
    ensure
      thread&.kill
      socket&.close
    end
  end
end
