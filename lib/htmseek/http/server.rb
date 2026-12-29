# frozen_string_literal: true

require "net/http"
require "openssl"
require "timeout"
require "zlib"

module Htmseek
  module Http
    # What a client knows of one server: how long to wait for it, and whether it is in trouble
    class Server
      PATIENCE = 3 # troubles in a row, then the server counts as down

      # What says that the server cannot be reached now. ArgumentError: Net::HTTP says so of a header with a line end in it
      DOWN = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError, Net::ProtocolError, Net::HTTPBadResponse,
               Net::HTTPHeaderSyntaxError, Zlib::Error,
               ArgumentError ].freeze

      # @return [Pace]
      attr_reader :pace

      # @param name [String]
      # @param pause [Numeric]
      def initialize(name, pause)
        @pace     = Pace.new(name, pause)
        @troubles = 0
      end

      # Its rules, and the wait that they ask for
      # @yieldreturn [Robots] when they are first needed
      # @return [Robots]
      def robots = @robots ||= yield.tap { pace.at_least(it.delay) }

      # Asks when it is time to, and counts the troubles that follow each other
      # @param address [String]
      # @raise [Trouble, Unavailable]
      def ask(address, &)
        pace.turn(&).tap { @troubles = 0 }
      rescue Trouble, *DOWN => e
        @troubles += 1
        raise (@troubles < PATIENCE ? Trouble : Unavailable), "#{Address.shown(address)} could not be read: #{Letters.convert(e.message, "UTF-8")[0, 200]}"
      rescue Refused, Gone, Skip
        @troubles = 0
        raise
      end
    end
  end
end
