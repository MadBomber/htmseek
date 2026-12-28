# frozen_string_literal: true

module Htmseek
  module Http
    # Where a redirect may lead
    #
    # elsewhere - whether to another server, too
    # spelling  - gives the one spelling of an address: (text, base) -> String or nil, see Address.tidy
    class Redirects < Value.define(elsewhere: false, spelling: Address.method(:tidy))
      # @param address [String] what was asked
      # @param onward [String] what the server says instead
      # @return [String] the next address to ask
      # @raise [Refused] it is no web address, or one without encryption
      # @raise [Elsewhere]
      def follow(address, onward)
        target = Address.tidy(spelling.call(onward, address))
        from   = Address.shown(address)
        raise Refused, "#{from} leads to #{Address.shown(onward)}, which is no web address" unless target
        raise Refused, "#{from} leads to an address without encryption" if address.start_with?("https:") && !target.start_with?("https:")
        return target if elsewhere || Address.server(target) == Address.server(address)

        raise Elsewhere, "#{from} leads to another server, #{Address.shown(target)}. If that is the site you mean, attach that address"
      end
    end
  end
end
