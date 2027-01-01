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
    # was loaded. So a file is a plugin's when one of its two names, as given or
    # where it is, begins with one of a folder's. code is those beginnings, made
    # once for a block (see Contracts.beginnings); a file is looked at when it is
    # first met, and known keeps what was found, as #go_on? is asked at every use
    # of what is refused.
    Others = Data.define(:threads, :code, :known) do
      # @raise [NoFolder] see Contracts.folder
      def initialize(threads:, code:, known: {}) = super(threads:, code: Contracts.beginnings(code), known:)

      # @return [Boolean] whether the current thread is one of them
      def go_on? = threads.include?(Thread.current) && (code.empty? || caller_locations.none? { ours?(it.absolute_path) })

      # @param file [String, nil] of a place in the code; nil for code that is of no file
      # @return [Boolean] whether it is in a folder of the plugins, by whatever links either is named
      def ours?(file) = known.fetch(file) { known[file] = !file.nil? && Contracts.names(file).any? { it.start_with?(*code) } }
    end

    # What was given as a folder of plugins names none. An error of the caller,
    # said when the block opens: nothing would be refused in a folder that is not
    # named, and everything in one that is the root.
    class NoFolder < ArgumentError; end

    module_function

    # @param folders [Array<String, Pathname>] folders of plugins, or of one plugin
    # @return [Array<String>] how the path of a file in them begins: the names of each folder and of each
    #   plugin in it, as a plugin may be a link of its own in a plain folder
    # @raise [NoFolder]
    def beginnings(folders)
      named = folders.map { folder(it) }
      [ *named, *named.flat_map { plugins_in(it) } ].flat_map { names(it) }.map { "#{it}/" }.uniq
    end

    # @param given [String, Pathname, nil]
    # @return [Pathname] from the root, as it was given
    # @raise [NoFolder] for nothing, the root, and what is no path
    def folder(given)
      text = given.to_s
      raise ArgumentError, "it is empty" if text.empty?

      Pathname(text).expand_path.tap { raise ArgumentError, "it is the root" if it.root? }
    rescue ArgumentError => e
      raise NoFolder, "#{given.inspect} names no folder of plugins: #{e.message}"
    end

    # The folders of a folder. Of a folder of plugins they are the plugins; of
    # one plugin its lib, app and so on, which are in it anyway.
    #
    # @param folder [Pathname]
    # @return [Array<Pathname>] none of what is no folder, or cannot be read
    def plugins_in(folder)
      folder.children.select(&:directory?)
    rescue SystemCallError
      []
    end

    # @param path [String, Pathname] of a folder or a file
    # @return [Array<String>] as it was given, and where it really is when that is elsewhere
    def names(path) = [ path.to_s, Plugins.real(path).to_s ].uniq

    # @yield with every new network connection refused
    # @raise [Forbidden] when one is made
    def without_network(&) = refusing([ [ TCPSocket, :open ], [ TCPSocket, :new ], [ Socket, :tcp ] ], "the network", &)

    # @param code [Array<String, Pathname>] folders of the plugins, or of one plugin, also when named through a link. A thread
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

    # The libraries that every connection is made with, HTM's too
    DRIVERS = %w[sequel pg sqlite3].freeze

    # @return [Array<Array(Object, Symbol)>] every way to a database: new connections, and those that somebody has
    #   already. The drivers are loaded for that: what loads one inside the block, or loads HTM there, would else
    #   have a way that was not there to be refused when the block opened
    def memory = load_drivers && (htm_ways + sequel_ways + record_ways + driver_ways)

    # @param names [Array<String>]
    # @return [Array<String>] those that are there; one that is in no gem of the bundle cannot be used in the block either
    def load_drivers(names = DRIVERS)
      names.select do |name|
        require name
        true
      rescue LoadError
        false
      end
    end

    # The constant may be there without the library: with htm as a gem from a folder, Bundler reads its gemspec,
    # which requires its version and so leaves HTM with nothing in it. Its ways are named all the same, as the
    # library may be loaded inside the block (see Later).
    #
    # @param htm [Module, nil] the constant HTM, when it is there
    # @return [Array<Array(Object, Symbol)>] the ways to its database
    def htm_ways(htm = (::HTM if defined?(::HTM))) = htm ? [ [ htm, :new ], [ htm, :db ] ] : []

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
      why     = -> { tried.push("it used #{what}").last }
      guarded = ways.reduce(block) do |inner, (object, name)|
        proc { Later.way?(object, name) ? Later.refusing(object, name, others, why, &inner) : object.stub(name, refusal(object.method(name), others, &why), &inner) }
      end
      guarded.call
    ensure
      tell(tried)
    end

    # @param tried [Array<String>]
    # @raise [Forbidden] when something was
    def tell(tried) = tried.each { raise Forbidden, it }

    # A way that an object does not have when a block opens can come to be inside it: the library that defines it
    # is loaded there. A stub could not stand in for what is not there, and a method put in its place would be
    # written over by the real one. So a module goes before the object's own methods, once and for good, and holds
    # the way: while a block is open it refuses as a stub does, and otherwise it passes on to what is behind it, which
    # is no method as long as there is none. One difference stays: the object answers respond_to? for the way from then on.
    module Later
      @held = {}
      @open = Hash.new { |open, key| open[key] = [] }

      class << self
        # @return [Boolean] whether the way is held here: the object has no such method, or had none at an earlier block
        def way?(object, name) = @held.key?(key(object, name)) || !object.respond_to?(name, true)

        # @param others [Others] to whom the way is not refused
        # @param why [#call] gives the reason, and notes that it was tried
        # @yield with the way refused
        # @return [Object] what the block returns
        def refusing(object, name, others, why)
          hold(object, name)
          @open[key(object, name)].push([ others, why ])
          yield
        ensure
          @open[key(object, name)].pop
        end

        # Blocks may be open inside one another, and a thread that one of them lets go on may be refused by another
        #
        # @return [#call, nil] why the current thread is refused this way, by the innermost open block that refuses it
        def refused(object, name) = @open[key(object, name)].reverse_each.find { |others, _| !others.go_on? }&.last

        def key(object, name) = [ object.object_id, name ]

        # Puts the module before the object's own methods, once
        def hold(object, name)
          @held[key(object, name)] ||= Module.new do
            define_method(name) do |*given, **more, &block|
              why = Later.refused(self, name)
              raise(Forbidden, why.call) if why

              super(*given, **more, &block)
            end
          end.tap { object.singleton_class.prepend(it) }
        end
      end
    end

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

%w[exports declared attaching source reading reading_attachment enricher domain facets views settings theme vocabulary tables engine names searches].each { require_relative "contracts/#{it}" }
