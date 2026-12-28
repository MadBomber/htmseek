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
end
