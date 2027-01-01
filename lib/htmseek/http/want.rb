# frozen_string_literal: true

module Htmseek
  module Http
    # An answer. `address` is where it came from in the end,
    # after redirects. `way` has the codes of those
    Reply = Data.define(:address, :headers, :body, :way) do
      def initialize(way: [], **) = super

      # @return [Boolean] whether it will be found there tomorrow, too
      def lasting? = (way - %w[301 308]).empty?

      # @return [String] such as "text/html; charset=utf-8"
      def content_type = headers.fetch("content-type", "")

      # @return [String] the body as letters
      def text = Letters.read(body, charset)

      # @return [String, nil]
      def charset = content_type[/charset\s*=\s*"?([^\s";]+)/i, 1]

      # @return [Hash{String => String}, nil] for Entry#note or Document#note: what to give to
      #   Client#get next time, so that the server need not send the same again
      def note = Marks.of(self)

      # @return [String, nil] where a redirect leads
      def onward = headers["location"]
    end

    # What is asked for, and how an answer is read
    #
    # largest - bytes, unpacked
    # types   - Array such as ["text/html"]; nil: any
    # cut     - whether the first part is taken of what is larger, instead of nothing
    # robots  - whether robots.txt is asked first, and obeyed
    class Want < Value.define(:largest, types: nil, cut: false, robots: false)
      # @return [String] as the request says it
      def accept = types ? types.join(", ") : "*/*"

      # @param address [String]
      # @param response [Net::HTTPResponse] its body not read yet
      # @return [Reply] without a body when it is a redirect
      # @raise [Htmseek::Gone, Htmseek::Unavailable, Htmseek::Skip, Refused, Trouble]
      def take(address, response)
        code    = response.code
        headers = Letters.headers(response)
        return Reply.new(address:, headers:, body: "", way: [ code ]) if %w[301 302 303 307 308].include?(code) && headers.key?("location")

        check_code(address, code, headers["retry-after"])
        check_type(address, headers["content-type"].to_s)
        check_packing(address, headers["content-encoding"].to_s)
        Reply.new(address:, headers: headers.except("location"), body: body(address, response))
      end

      # @param code [String] such as "404"
      # @param later [String, nil] the header Retry-After
      def check_code(address, code, later = nil)
        shown = Address.shown(address)
        case code
        when "200" then nil
        when "404", "410" then raise Gone, "#{shown} is not there"
        when "429" then raise Unavailable.new("#{shown} answered that it is asked too often", wait: RetryAfter.seconds(later))
        when /\A5/ then raise Trouble.new("the server answered #{code}", wait: RetryAfter.seconds(later))
        else raise Refused.new("#{shown} answered #{code}", status: code)
        end
      end

      # The type in the message is the server's word: only letters that can be printed, and not many
      # @param given [String] such as "text/html; charset=utf-8"
      def check_type(address, given)
        type = given[/\A[^;\s]+/].to_s.downcase
        return if types.nil? || types.include?(type)

        raise Skip, "#{Address.shown(address)} is of the type #{type.empty? ? "unknown" : type.gsub(/[^\x21-\x7e]/, "")[0, 100]}"
      end

      # Net::HTTP unpacks these, and gives the bytes of any other as they came
      # @param given [String] such as "gzip"
      def check_packing(address, given)
        raise Refused, "#{Address.shown(address)} is packed in a way that was not asked for" unless [ "", "none", "identity", "gzip", "x-gzip", "deflate" ].include?(given.downcase)
      end

      # @return [String] bytes
      def body(address, response)
        whole = "".b
        response.read_body do |part|
          whole << part
          next if whole.bytesize <= largest
          raise Refused, "#{Address.shown(address)} is too large" unless cut

          return whole.byteslice(0, largest)
        end
        whole
      end
    end
  end
end
