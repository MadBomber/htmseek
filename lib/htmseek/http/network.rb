# frozen_string_literal: true

require "net/http"
require "openssl"

module Htmseek
  module Http
    # Connects to servers that may be asked, and to no other
    class Network
      # Closes the socket when a time limit ends the greeting of an encrypted connection.
      # Net::HTTP does so for a StandardError only, and what Timeout raises is none. It has
      # no public place for this: a test tells when a net-http does it another way.
      # A module, as WebMock puts a class of its own in the place of Net::HTTP
      module LeavesNothingOpen
        private

        def ssl_socket_connect(socket, _seconds)
          super
          greeted = true
        ensure
          socket.close unless greeted
        end
      end

      # @param quiet [Numeric] seconds to connect, and to wait for more
      def initialize(quiet)
        @quiet   = quiet
        @numbers = {}
      end

      # The connection goes to the number that was looked at, so that a name cannot
      # mean one computer now and another a moment later. No proxy for the same reason.
      # An answer that ends before its end is an error (ignore_eof)
      # @param uri [URI::HTTP]
      # @return [Net::HTTP] open; the caller closes it
      # @raise [Closed]
      def connect(uri)
        prepare(uri).start
      end

      # @param uri [URI::HTTP]
      # @return [Net::HTTP] not open yet
      # @raise [Closed]
      def prepare(uri)
        host = uri.hostname
        Net::HTTP.new(host, uri.port, nil).extend(LeavesNothingOpen).tap do |http|
          http.ipaddr      = number(host)
          http.use_ssl     = uri.is_a?(URI::HTTPS)
          http.verify_mode = OpenSSL::SSL::VERIFY_PEER
          http.max_retries = 0
          http.ignore_eof  = false
          http.open_timeout = http.read_timeout = http.write_timeout = @quiet
        end
      end

      # @param host [String] a name, or a number however it is written
      # @return [String] the number of the server
      # @raise [Closed] when one of its numbers may not be asked
      def number(host)
        numbers  = @numbers[host] ||= Http.names.call(host)
        intranet = Http.intranet?
        raise Closed, "#{host} is not #{"in this network or " if intranet}on the public internet" unless numbers.any? && numbers.all? { Numbers.open?(it, intranet:) }

        numbers.first
      end
    end
  end
end
