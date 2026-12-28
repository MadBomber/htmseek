# frozen_string_literal: true

require "net/http"

module Htmseek
  module Http
    # One request to one address, and what its answer means
    #
    # note - see Marks: then only something new is wanted
    # form - Hash to be sent; nil: nothing is
    # way  - the codes of the redirects that led here
    class Question < Value.define(:address, :want, note: nil, form: nil, way: [])
      # @return [URI::HTTP]
      # @raise [Refused]
      def uri
        uri   = Address.parse(address)
        wrong = if !Address.web?(uri) then "is no web address"
        elsif uri.userinfo then "was given with a name or a password in it"
        end
        raise Refused, "#{Address.shown(address)} #{wrong}" if wrong

        uri
      end

      # @param agent [String] who is asking
      # @return [Net::HTTPRequest]
      def request(agent)
        headers = { "User-Agent" => agent, "Accept" => want.accept, **marks }
        return Net::HTTP::Get.new(uri, headers) unless form

        Net::HTTP::Post.new(uri, headers).tap { it.set_form_data(form) }
      end

      # The rest of an answer that is not wanted is left unread
      # @param http [Net::HTTP] open
      # @param agent [String]
      # @return [Reply, :unchanged]
      def ask(http, agent) = http.request(request(agent)) { |response| return answer(response) }

      # @param response [Net::HTTPResponse] its body not read yet
      # @return [Reply, :unchanged]
      def answer(response)
        return UNCHANGED if response.code == "304" && marks.any?

        reply = want.take(address, response)
        reply.with(way: way + reply.way)
      end

      # Marks are of one address, so they are not told to another, such as one that a redirect leads to
      # @return [Hash{String => String}] headers
      def marks = Marks.address(note) == address ? Marks.headers(note) : {}
    end
  end
end
