# frozen_string_literal: true

require "prism"
require "pathname"

module Htmseek
  module Contracts
    # What a plugin may name of the core, and nothing else: so that the core can change without breaking a
    # plugin that is a gem of its own. The code is read, not run. The test supplies:
    #
    #   folder - Pathname of the plugin, with its lib, app, config and public
    #
    #   class AuthorsNamesTest < Minitest::Test
    #     include Htmseek::Contracts::Names
    #     def folder = Pathname(__dir__).join("../../../plugins/authors")
    #   end
    #
    # The list for people is docs/writing-plugins/api.md, which a test holds to what is written here.
    module Names
      # Where the core is
      ROOT = Pathname(__dir__).join("../../..").expand_path

      # The constants of the core that a plugin may name, beside all that lib/htmseek/plugin_api defines
      # (Htmseek::Facet, Htmseek::Document, ...). All below these are meant too.
      PUBLIC = %w[Htmseek::Search Htmseek::Library Htmseek::Adopting Htmseek::Http].freeze
      # The same, but not what is below them
      ALONE  = %w[Htmseek Htmseek::PluginController Htmseek::Settings].freeze
      # What the module Htmseek itself may be asked
      CALLS  = %w[register].freeze
      # What leads to a database, HTM's or the application's
      DATABASES = %w[HTM Sequel ActiveRecord PG SQLite3].freeze
      # The one file of the core that a script may import; its head says what each name is
      SCRIPT = "/js/plugin.js"
      # What that file exports
      SCRIPT_NAMES = %w[ARTICLE FIELD INK SPAN asView capital count day fit h href list plural].freeze
      # The core's own tables begin so; a plugin's may not (Htmseek::Tables#reserved?)
      OWN_TABLE = /\bhtmseek_[a-z0-9_]+/
      # HTM's tables and the application's, which no statement of a plugin may name
      TABLES = %w[authority_records entities entity_aliases entity_identifiers file_sources namespace_domains node_entities node_links node_relationships
                  node_tags nodes profile_entries recall_logs robot_nodes robots schema_migrations step_failures tags vocabulary_terms
                  ar_internal_metadata articles feed_articles feed_runs feeds import_queues sessions users].freeze
      # A text that reads as a statement and names one of them. A sentence may say "from tags"
      STATEMENT = /\A(?=.*\b(?:select|insert|delete|update|create|drop|alter|truncate)\b).*?\b(?:from|join|into|update|table)\s+"?(?:#{TABLES.join("|")})\b/im
      # A comment, which is passed over, or one of the ways to import: from a file, a file alone, later, or later from what is not written out
      IMPORT = %r{//[^\n]*|/\*.*?\*/|\b(?:import|export)\b[^;'"`()]*?\bfrom\s*["'](?<from>[^"']+)["']|\bimport\s*["'](?<bare>[^"']+)["']|\bimport\s*\(\s*["'](?<late>[^"']+)["']\s*\)|\b(?<unsaid>import)\s*\(}m

      # Something that a file names. name: as it is written; scopes: the modules it stands in, outermost first
      Named = Data.define(:name, :scopes, :file, :line) do
        def to_s = "#{name} (#{file}:#{line})"
      end

      # A call of something on a constant. first: its first argument when that is a text
      Call = Data.define(:on, :name, :first)

      # A text or a symbol
      Text = Data.define(:text, :file, :line)

      # All that some Ruby files say. defined: full names
      Read = Data.define(:defined, :named, :calls, :texts) do
        def self.none = new(defined: [], named: [], calls: [], texts: [])

        def +(other) = Read.new(**to_h.to_h { |part, list| [ part, list + other.public_send(part) ] })
      end

      # Reads one Ruby file
      class Reader < Prism::Visitor
        # @return [String, nil] a constant as it is written; nil for what is no plain path, such as self.class::LIMIT
        def self.path(node)
          case node
          when Prism::ConstantReadNode then node.name.to_s
          when Prism::ConstantPathNode
            return "::#{node.name}" unless node.parent

            path(node.parent)&.then { "#{it}::#{node.name}" }
          end
        end

        # @return [String, nil] the first argument of a call, when it is a text
        def self.first_text(call) = call.arguments&.arguments&.first.then { it.unescaped if it.is_a?(Prism::StringNode) }

        # @param file [String] as a message says it
        def initialize(file)
          super()
          @file   = file
          @scopes = []
          @read   = Read.none.to_h
        end

        # @param source [String]
        # @return [Read]
        def read(source)
          Prism.parse(source).value.accept(self)
          Read.new(**@read)
        end

        def visit_module_node(node) = opened(node)
        def visit_class_node(node)  = opened(node) { visit(node.superclass) }

        def visit_constant_read_node(node) = @read[:named] << named(node)

        # Only the whole path is a name: Htmseek::Query::Filter is not also Htmseek::Query
        def visit_constant_path_node(node) = Reader.path(node) ? @read[:named] << named(node) : super

        def visit_constant_write_node(node)
          @read[:defined] << full(node.name.to_s)
          super
        end

        def visit_constant_path_write_node(node)
          Reader.path(node.target)&.then { @read[:defined] << full(it) }
          visit(node.value)
        end

        def visit_call_node(node)
          on = node.receiver
          @read[:calls] << Call.new(on: named(on), name: node.name.to_s, first: Reader.first_text(node)) if on && Reader.path(on)
          super
        end

        def visit_string_node(node)   = text(node)
        def visit_symbol_node(node)   = text(node)
        def visit_x_string_node(node) = text(node)

        # A text of several lines, or with something put in, is read as one too: a statement is seldom on one line
        def visit_interpolated_string_node(node)
          text(node, node.parts.map { it.is_a?(Prism::StringNode) ? it.unescaped : " " }.join)
          super
        end

        private

        def named(node) = Named.new(name: Reader.path(node), scopes: @scopes, file: @file, line: node.location.start_line)

        def text(node, text = node.unescaped) = @read[:texts] << Text.new(text: text.to_s.scrub, file: @file, line: node.location.start_line)

        # A class or module that is opened is named too: one of the core's own may not be opened
        def opened(node)
          name = full(Reader.path(node.constant_path))
          @read[:named] << named(node.constant_path)
          @read[:defined] << name
          yield if block_given?
          outer, @scopes = @scopes, name.split("::")
          visit(node.body)
          @scopes = outer
        end

        # @param name [String] as it is written where it is defined
        # @return [String] from the top
        def full(name) = name.start_with?("::") ? name.delete_prefix("::") : [ *@scopes, name ].join("::")
      end

      class << self
        # @param folder [Pathname]
        # @param files [String] a pattern below it
        # @return [Read] of all its Ruby files
        def read(folder, files = "**/*.{rb,rake}")
          folder.glob(files).sort.sum(Read.none) { Reader.new(it.relative_path_from(folder).to_s).read(it.read) }
        end

        # @param names [Array<String>] full names
        # @return [Set<String>] with every name that they are below
        def with_parents(names) = names.flat_map { parents(it) }.to_set

        # @return [Array<String>] the name and all that it is below, the longest first
        def parents(name) = name.split("::").then { |parts| parts.size.downto(1).map { parts.first(it).join("::") } }

        # @return [Set<String>] every constant that the core defines, by its full name
        def core = @core ||= with_parents(%w[lib/htmseek.rb lib/htmseek/**/*.rb app/**/*.rb].sum(Read.none) { read(ROOT, it) }.defined)

        # @return [Set<String>] those of them that a plugin is written against
        def api = @api ||= with_parents(read(ROOT, "lib/htmseek/plugin_api/**/*.rb").defined) - [ "Htmseek" ]

        # @param name [String] a full name of the core
        # @return [Boolean] whether a plugin may name it
        def public?(name) = ALONE.include?(name) || parents(name).any? { PUBLIC.include?(it) || api.include?(it) }

        # What a name means where it stands, as far as reading tells: the innermost scope in which its first
        # part is known decides, as in Ruby
        #
        # @param named [Named]
        # @param own [Set<String>] what the plugin defines itself
        # @return [Array(Symbol, String)] :own, :core or :other, and the full name
        def meaning(named, own)
          name = named.name
          return whose(name.delete_prefix("::"), own) if name.start_with?("::")

          scopes = named.scopes
          head   = name.split("::").first
          found  = scopes.size.downto(0).map { scopes.first(it) }.find { |scope| known?([ *scope, head ].join("::"), own) }
          whose([ *found, name ].join("::"), own)
        end

        def known?(name, own) = own.include?(name) || core.include?(name)

        # The longest part of the name that somebody defines says whose it is; what both define, such as
        # Htmseek, is the core's. What is below Htmseek and unknown to the core and to the plugin is another
        # plugin's: the module is the place of them all
        #
        # @return [Array(Symbol, String)]
        def whose(name, own)
          longest = parents(name).find { known?(it, own) }
          return [ :other, name ] if longest.nil? || (longest == "Htmseek" && name != longest)

          [ core.include?(longest) ? :core : :own, name ]
        end

        # @param read [Read] of a plugin
        # @return [Array<String>] the constants of the core that it names and may not, with their places
        def forbidden(read)
          own = with_parents(read.defined)
          read.named.filter_map { |named| meaning(named, own).then { |whose, name| "#{name} (#{named.file}:#{named.line})" if whose == :core && !public?(name) } }
        end

        # @return [Array<String>] what it names that leads to a database
        def databases(read)
          own = with_parents(read.defined)
          read.named.filter_map { |named| meaning(named, own).then { |whose, name| named.to_s if whose == :other && DATABASES.include?(name.split("::").first) } }
        end

        # @return [Array<String>] what it asks the module Htmseek beside CALLS, and what it asks about the core's own settings
        def calls(read)
          own = with_parents(read.defined)
          read.calls.filter_map do |call|
            name, at = meaning(call.on, own).last, "(#{call.on.file}:#{call.on.line})"
            next "Htmseek.#{call.name} #{at}" if name == "Htmseek" && !CALLS.include?(call.name)

            "Htmseek::Settings.#{call.name}(\"core\") #{at}" if name == "Htmseek::Settings" && call.first == "core"
          end
        end

        # @return [Array<String>] the texts and symbols that name a table of the core, of HTM or of the application
        def tables(read)
          read.texts.filter_map { |text| (text.text[OWN_TABLE] || text.text[STATEMENT])&.then { "#{it} (#{text.file}:#{text.line})" } }
        end

        # @param source [String] of a script
        # @return [Array<String>] what it imports; "import(...)" for what is not written out
        def imports(source)
          source.to_enum(:scan, IMPORT).filter_map { Regexp.last_match.then { it[:from] || it[:bare] || it[:late] || (it[:unsaid] && "import(...)") } }
        end

        # @param address [String] what a script of the plugin imports
        # @param plugin [String] the name its own files are served under
        # @return [Boolean] whether it is the core's file for plugins, or one of the plugin's own
        def own_script?(address, plugin) = address == SCRIPT || address.start_with?("./", "../", "/plugins/#{plugin}/")

        # @param folder [Pathname] of a plugin
        # @return [Array<String>] what its scripts import and may not
        def scripts(folder)
          plugin = folder.basename.to_s
          folder.glob("**/*.{js,mjs}").sort.flat_map do |file|
            imports(file.read).reject { own_script?(it, plugin) }.map { "#{it} (#{file.relative_path_from(folder)})" }
          end
        end
      end

      def test_it_names_no_constant_of_the_core_that_is_not_public
        assert_empty Names.forbidden(Names.read(folder)), "these are the core's own and may change; docs/writing-plugins/api.md lists what a plugin may call"
      end

      def test_it_names_nothing_that_leads_to_a_database
        assert_empty Names.databases(Names.read(folder)), "a plugin sees no database; Htmseek::Search, Htmseek::Library and Htmseek::Adopting read and write for it"
      end

      def test_it_asks_the_module_and_the_settings_only_what_is_public
        assert_empty Names.calls(Names.read(folder)), "of the module Htmseek a plugin calls register, and of the settings it reads a section of its own"
      end

      def test_it_names_no_table_that_is_not_its_own
        assert_empty Names.tables(Names.read(folder)), "these are tables of the core, of HTM or of the application"
      end

      def test_its_scripts_import_only_the_file_for_plugins
        assert_empty Names.scripts(folder), "a script imports #{SCRIPT} and files of its own, and nothing else of the core"
      end
    end
  end
end
