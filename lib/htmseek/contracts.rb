# frozen_string_literal: true

require "json"
require "socket"
require "tmpdir"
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
  #     def edit!     = ... # one of its documents has another text from now on
  #     def vanish!   = ... # and one is no longer there
  #   end
  #
  # Only tests load this file; the application does not.
  module Contracts
    # Something that must not be used was used. No StandardError, so that the
    # rescue of a careful plugin does not take it for a failure of the network.
    class Forbidden < Exception; end # rubocop:disable Lint/InheritException

    module_function

    # @yield with every new network connection refused
    # @raise [Forbidden] when one is made
    def without_network(&) = refusing([ [ TCPSocket, :open ], [ TCPSocket, :new ], [ Socket, :tcp ] ], "the network", &)

    # @yield with HTM and its database out of reach, also through the models. The
    #   settings are still there to read: those of the files and the environment.
    # @raise [Forbidden] when one is asked for
    def without_memory(&) = unsaved_settings { refusing(memory, "HTM's database", &) }

    # @yield with no table of saved settings, so that reading a setting asks no database
    def unsaved_settings
      kept = Htmseek::Settings.store
      Htmseek::Settings.store = Htmseek::Settings::Store::None.new
      yield
    ensure
      Htmseek::Settings.store = kept
    end

    # @return [Array<Array(Object, Symbol)>] every way to the memory, of what is loaded
    def memory
      ways  = defined?(::HTM) ? [ [ ::HTM, :new ], [ ::HTM, :db ] ] : []
      ways += [ [ ::Sequel, :connect ], *::Sequel::DATABASES.map { [ it, :synchronize ] } ] if defined?(::Sequel)
      ways
    end

    # @param ways [Array<Array(Object, Symbol)>] objects and the methods of theirs that are refused
    # @param what [String] what they lead to
    # @yield
    # @return [Object] what the block returns
    # @raise [Forbidden] when one was called, also when the block hid it
    def refusing(ways, what, &block)
      tried  = []
      others = Thread.list - [ Thread.current ]
      answer = ways.reduce(block) do |inner, (object, name)|
        proc { object.stub(name, refusal(object.method(name), others) { tried.push("it used #{what}").last }, &inner) }
      end.call
      raise Forbidden, tried.first if tried.any?

      answer
    end

    # Work that was going on before is no matter of the block, so its threads get what they ask for
    #
    # @param way [Method] that is refused
    # @param others [Array<Thread>] to whom it is not
    # @yieldreturn [String] why
    # @return [Proc] to be there instead
    def refusal(way, others)
      lambda do |*given, **more, &block|
        others.include?(Thread.current) ? way.call(*given, **more, &block) : raise(Forbidden, yield)
      end
    end
  end
end

%w[exports declared source enricher domain facets views settings theme].each { require_relative "contracts/#{it}" }
