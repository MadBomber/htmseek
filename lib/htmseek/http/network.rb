# frozen_string_literal: true

require "net/http"
require "openssl"

module Htmseek
  module Http
    # Connects to servers that may be asked, and to no other
    class Network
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
        host = uri.hostname
        Net::HTTP.start(host, uri.port, nil, nil, nil, nil, ipaddr: number(host), use_ssl: uri.is_a?(URI::HTTPS), max_retries: 0, ignore_eof: false,
                                                            open_timeout: @quiet, read_timeout: @quiet, write_timeout: @quiet)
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
