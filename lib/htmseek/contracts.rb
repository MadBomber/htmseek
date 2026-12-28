# frozen_string_literal: true

require "json"
require "socket"
require "minitest/mock"
require_relative "plugin_api"

module Htmseek
  # What each hook promises, as tests. A plugin's test includes the module of its
  # hook and supplies the subject:
  #
  #   class PubmedSourceTest < Minitest::Test
  #     include Htmseek::Contracts::Source
  #     def source    = Htmseek::Pubmed::Source.new(attached(where: ADDRESS))
  #     def bad_where = "https://example.com"
  #     def down!     = stub_request(:get, ADDRESS).to_timeout
  #   end
  #
  # Only tests load this file; the application does not.
  module Contracts
    # Something that must not be used was used
    class Forbidden < StandardError; end

    module_function

    # @yield with every new network connection refused
    # @raise [Forbidden] when one is made
    def without_network(&)
      refuse = ->(*, **) { raise Forbidden, "it used the network" }
      TCPSocket.stub(:open, refuse) { TCPSocket.stub(:new, refuse) { Socket.stub(:tcp, refuse, &) } }
    end

    # @param memory [#new, #db, nil] HTM, when it is loaded
    # @yield with HTM out of reach
    # @raise [Forbidden] when it is asked for
    def without_memory(memory = defined?(::HTM) && ::HTM, &)
      return yield unless memory

      refuse = ->(*, **) { raise Forbidden, "it used HTM" }
      memory.stub(:new, refuse) { memory.stub(:db, refuse, &) }
    end
  end
end

%w[source enricher domain facets views settings theme].each { require_relative "contracts/#{it}" }
