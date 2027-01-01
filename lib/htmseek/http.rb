# frozen_string_literal: true

require_relative "plugin_api"

module Htmseek
  # Asks web servers for one address after the other, for plugins that read from
  # the network. Only a plugin that requires it loads it:
  #
  #   require "htmseek/http"
  #
  #   PAGE   = Htmseek::Http::Want.new(largest: 5_000_000, types: %w[text/html], robots: true)
  #   client = Htmseek::Http::Client.new(pause: 2)
  #   reply  = client.get("https://example.org/a", PAGE, note: attached.known[key]&.note)
  #   reply == Htmseek::UNCHANGED || reply.text
  #
  # It says what went wrong in the words of the core, so that a source can let
  # most of it pass: Unavailable, Gone and Skip. Refused and Trouble are ordinary
  # errors, which fail one document.
  #
  # Servers inside the own network are not asked, unless the setting
  # allow_intranet is on. See Network and Numbers.
  module Http
    # This one address cannot be read. Others may be
    class Refused < StandardError
      # @return [String, nil] what the server answered, such as "403"
      attr_reader :status

      def initialize(message = nil, status: nil)
        super(message)
        @status = status
      end
    end

    # The server is, or may be, a computer that nobody outside may ask
    class Closed < Refused; end

    # A redirect leads to another server
    class Elsewhere < Refused; end

    # The server did not answer, or not well. Once, it is this address's matter;
    # several times in a row, the server is down, which is Unavailable
    class Trouble < StandardError
      include Later
    end

    # All that get and post raise
    PROBLEMS = [ Refused, Trouble, Skip, Gone, Unavailable ].freeze

    # @return [#call] gives the numbers of a server's name. Tests put their own here, see http/made_up
    def self.names = @names || Address.method(:look_up)

    def self.names=(names)
      @names = names
    end

    # @return [Boolean] whether servers of the own network may be asked
    def self.intranet? = Settings.get("core", "allow_intranet")

    # @return [String] what every request says who is asking
    def self.agent
      given = Settings.get("core", "user_agent").gsub(/[^\x20-\x7e]/, "").strip
      given.empty? ? Settings.setting("core", "user_agent").default : given
    end
  end
end

%w[address numbers letters network pattern pace allowance retry_after want marks robots question exchange redirects server client].each { require_relative "http/#{it}" }
