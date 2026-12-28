# frozen_string_literal: true

require "ipaddr"
require "socket"

module Htmseek
  module Http
    # Which numbers of servers may be asked. What nobody thought of is closed
    module Numbers
      list = ->(*networks) { networks.map { IPAddr.new(it) }.freeze }

      # Never asked, whatever the settings say: this computer (0, 127), the neighbours on the
      # cable (169.254), where cloud machines keep their keys (there, and the numbers that stand
      # alone; 100.100.100.100 and fd7a:115c:a1e0::53 are this computer in a tailnet), networks of
      # tests and of tunnels, and many at once (224 and above)
      CLOSED = list.("0.0.0.0/8", "100.100.100.100", "100.100.100.200", "127.0.0.0/8", "168.63.129.16", "169.254.0.0/16", "192.0.0.0/24", "192.0.2.0/24",
                     "192.88.99.0/24", "198.18.0.0/15", "198.51.100.0/24", "203.0.113.0/24", "224.0.0.0/3",
                     "2001::/23", "2001:db8::/32", "2002::/16", "3fff::/20", "fd00:ec2::/32", "fd20:ce::/32", "fd7a:115c:a1e0::53")

      # The own networks, with those that a provider or Tailscale makes (100.64). Asked only where allow_intranet is on
      NEARBY = list.("10.0.0.0/8", "100.64.0.0/10", "172.16.0.0/12", "192.168.0.0/16", "fc00::/7")

      # All of the new internet that is in public use
      PUBLIC6 = IPAddr.new("2000::/3")

      module_function

      # @param ip [String]
      # @param intranet [Boolean]
      def open?(ip, intranet:)
        return false if own?(ip)

        kind = kind(ip)
        kind == :public || (kind == :nearby && intranet)
      end

      # A computer has numbers in its networks, too, and they may change while it runs
      # @param ip [String]
      # @return [Boolean] whether it is this computer. What is no number is .kind's matter
      def own?(ip)
        number = IPAddr.new(ip).native
        Socket.ip_address_list.any? { IPAddr.new(it.ip_address.sub(/%.*/, "")).native == number }
      rescue IPAddr::Error
        false
      end

      # @param ip [String]
      # @return [Symbol] :public, :nearby or :closed
      def kind(ip)
        number = IPAddr.new(ip).native
        return :closed if among?(CLOSED, number)
        return :nearby if among?(NEARBY, number)

        number.ipv4? || PUBLIC6.include?(number) ? :public : :closed
      rescue IPAddr::Error
        :closed
      end

      def among?(networks, number) = networks.any? { it.family == number.family && it.include?(number) }
    end
  end
end
