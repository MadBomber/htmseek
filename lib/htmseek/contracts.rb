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

    # The threads that were there before a block. What they do is no matter of the
    # block, so they get what they ask for, unless it is a plugin's code that asks:
    # a plugin may have a worker that it only tells what to do.
    #
    # A folder may be named through a link, and so may a file: Ruby alone names the
    # file of running code by where it really is, with bootsnap it is named as it
    # was loaded. So both are resolved before they are compared: code, the folders
    # of the plugins, once for a block, and a file when it is first met; known
    # keeps what was found, as #go_on? is asked at every use of what is refused.
    Others = Data.define(:threads, :code, :known) do
      def initialize(threads:, code:, known: {}) = super(threads:, code: code.map { "#{Plugins.real(it)}/" }.uniq, known:)

      # @return [Boolean] whether the current thread is one of them
      def go_on? = threads.include?(Thread.current) && (code.empty? || caller_locations.none? { ours?(it.absolute_path) })

      # @param file [String, nil] of a place in the code; nil for code that is of no file
      # @return [Boolean] whether it is in a folder of the plugins, by whatever links either is named
      def ours?(file) = known.fetch(file) { known[file] = !file.nil? && Plugins.real(file).to_s.start_with?(*code) }
    end

    module_function

    # @yield with every new network connection refused
    # @raise [Forbidden] when one is made
    def without_network(&) = refusing([ [ TCPSocket, :open ], [ TCPSocket, :new ], [ Socket, :tcp ] ], "the network", &)

    # @param code [Array<String, Pathname>] folders of the plugins, also when named through a link. A thread
    #   of theirs is refused the memory also when it was there before.
    # @yield with every database out of reach, HTM's and the application's, also through the models. The
    #   settings are still there to read: those of the files and the environment.
    # @raise [Forbidden] when one is asked for
    def without_memory(code: Plugins.paths, &) = unsaved_settings { refusing(memory, "a database", code:, &) }

    # @yield with no table of saved settings, so that reading a setting asks no database
    def unsaved_settings
      kept = Htmseek::Settings.store
      Htmseek::Settings.store = Htmseek::Settings::Store::None.new
      yield
    ensure
      Htmseek::Settings.store = kept
    end

    # @return [Array<Array(Object, Symbol)>] every way to a database, of what is loaded: new
    #   connections, and those that somebody has already
    def memory = htm_ways + sequel_ways + record_ways + driver_ways

    def htm_ways = defined?(::HTM) ? [ [ ::HTM, :new ], [ ::HTM, :db ] ] : []

    def sequel_ways
      return [] unless defined?(::Sequel)

      [ [ ::Sequel, :connect ], [ ::Sequel::Database, :connect ], *::Sequel::DATABASES.map { [ it, :synchronize ] } ]
    end

    # A pool or a connection may have been taken before. Whatever a connection is
    # asked for goes through its with_raw_connection, which is private.
    def record_ways
      return [] unless defined?(::ActiveRecord::Base)

      handler = ::ActiveRecord::Base.connection_handler
      pools   = handler.connection_pool_list(:all)
      [ [ handler, :retrieve_connection_pool ], *pools.product(%i[checkout lease_connection with_connection]), *pools.flat_map(&:connections).map { [ it, :with_raw_connection ] } ]
    end

    # The drivers themselves, by every name that opens a connection
    def driver_ways
      ways = []
      ways += [ [ ::PG, :connect ], *%i[new open connect async_connect sync_connect connect_start setdb setdblogin].map { [ ::PG::Connection, it ] } ] if defined?(::PG::Connection)
      ways += [ [ ::SQLite3::Database, :new ], [ ::SQLite3::Database, :open ] ] if defined?(::SQLite3::Database)
      ways
    end

    # @param ways [Array<Array(Object, Symbol)>] objects and the methods of theirs that are refused
    # @param what [String] what they lead to
    # @param code [Array<String, Pathname>] see .without_memory
    # @yield
    # @return [Object] what the block returns
    # @raise [Forbidden] when one was called, also when the block hid it or made another error of it
    def refusing(ways, what, code: [], &block)
      tried   = []
      others  = Others.new(Thread.list - [ Thread.current ], code)
      guarded = ways.reduce(block) do |inner, (object, name)|
        proc { object.stub(name, refusal(object.method(name), others) { tried.push("it used #{what}").last }, &inner) }
      end
      guarded.call
    ensure
      tell(tried)
    end

    # @param tried [Array<String>]
    # @raise [Forbidden] when something was
    def tell(tried) = tried.each { raise Forbidden, it }

    # What the current thread gets that asks for something refused
    #
    # @param way [Method] that is refused
    # @param others [Others] to whom it is not
    # @yieldreturn [String] why
    # @return [Proc] to be there instead
    def refusal(way, others)
      lambda do |*given, **more, &block|
        others.go_on? ? way.call(*given, **more, &block) : raise(Forbidden, yield)
      end
    end
  end
end

%w[exports declared source enricher domain facets views settings theme].each { require_relative "contracts/#{it}" }
