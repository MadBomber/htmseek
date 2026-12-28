# frozen_string_literal: true

require "socket"
require "uri"

module Htmseek
  module Http
    # Addresses on the web: one spelling for each, and their parts
    module Address
      # Longest address that a message shows
      SHOWN = 300

      # Names in a query whose value may be a secret
      SECRET = /key|token|secret|passw|pwd|auth|signature|\Asig\z|session|credential/i

      module_function

      # @param text [String] an address as somebody wrote it
      # @param base [String, nil] the address it was written at
      # @return [String, nil] its one spelling; nil for what is no web address, or has a password in it
      def tidy(text, base = nil)
        uri = parse(text, base)
        spell(uri) if web?(uri) && !uri.userinfo
      end

      # @return [URI, nil]
      def parse(text, base = nil)
        plain = escape(text.to_s.strip)
        base ? URI.join(base, plain) : URI.parse(plain)
      rescue URI::Error
        nil
      end

      # @param uri [URI, nil]
      # @return [Boolean] whether it is http or https, and names a server
      def web?(uri) = uri.is_a?(URI::HTTP) && !uri.host.to_s.empty?

      # @param uri [URI::HTTP]
      # @return [String]
      def spell(uri, scheme: uri.scheme, query: uri.query)
        "#{scheme}://#{uri.host.downcase}#{port(uri)}#{straight(even(uri.path))}#{"?#{even(query)}" unless query.to_s.empty?}"
      end

      # @param text [String] in any letters
      # @return [String] with every byte that may not be in an address written as %XX
      def escape(text) = text.b.gsub(/[^\x21-\x7e]|["<>\\^`{|}]/n) { format("%%%02X", it.ord) }.force_encoding("UTF-8")

      # @param text [String] a part of an address
      # @return [String] with %XX only where it is needed, and in capital letters
      def even(text)
        text.gsub(/%\h\h/) do |code|
          letter = code[1, 2].hex.chr
          letter.match?(/[A-Za-z0-9._~-]/) ? letter : code.upcase
        end
      end

      # @param path [String]
      # @return [String] without "." and ".." in it
      def straight(path)
        steps = path.split("/", -1).drop(1)
        steps << "" if %w[. ..].include?(steps.last)
        kept = steps.each_with_object([]) do |step, way|
          case step
          when "." then nil
          when ".." then way.pop
          else way << step
          end
        end
        "/#{kept.join("/")}"
      end

      # @return [String] the port, if it is not the usual one
      def port(uri)
        number = uri.port
        number == uri.default_port ? "" : ":#{number}"
      end

      # @return [String] server and port
      def server(address) = address[%r{\Ahttps?://([^/?#]+)}, 1].to_s

      # @return [String] such as "https://example.org"
      def root(address) = address[%r{\Ahttps?://[^/?#]+}].to_s

      # @return [String] path and query
      def rest(address) = address[%r{\Ahttps?://[^/]+(.*)}, 1].to_s

      # @param text [String] an address, also one that is none
      # @return [String] as a message may show it: without a password, and without the values that may be secrets
      def shown(text)
        plain = Letters.convert(text.to_s, "UTF-8").sub(%r{\A([a-z][a-z0-9+.-]*:)?//[^/?\#]*@}i) { "#{$1}//" }
        front, query = plain.split("?", 2)
        [ front, *query&.split("&")&.map { hidden(it) }&.join("&") ].join("?")[0, SHOWN]
      end

      # @param pair [String] such as "id=3"
      def hidden(pair)
        name = pair[/\A[^=]*/]
        name.match?(SECRET) ? "#{name}=..." : pair
      end

      # @param host [String]
      # @return [Array<String>] its numbers, those of the old internet first
      # @raise [SocketError] when there is no such name
      def look_up(host)
        Addrinfo.getaddrinfo(host, nil, nil, :STREAM).sort_by { it.ipv4? ? 0 : 1 }.map(&:ip_address)
      end
    end
  end
end
