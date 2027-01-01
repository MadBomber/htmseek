# frozen_string_literal: true

require "prism"
require "pathname"

module Htmseek
  module Contracts
    # What a plugin may name of the core, and nothing else: so that the core can change without breaking a
    # plugin that is a gem of its own. The code is read, not run. The test supplies:
    #
    #   folder      - Pathname of the plugin, with its lib, app, config and public
    #   tests       - Pathname of the plugin's own tests, if they are not below folder: they are held to the same list,
    #                 and may name the contracts and the stand-ins of Htmseek::Contracts beside it
    #   plugin_name - only when the plugin has no entry file lib/htmseek-<name>.rb to tell it: "authors"
    #
    #   class AuthorsNamesTest < Minitest::Test   # test/names_test.rb of the gem htmseek-authors
    #     include Htmseek::Contracts::Names
    #     def folder = Pathname(__dir__).join("..").expand_path
    #     def tests  = Pathname(__dir__)
    #   end
    #
    # The list for people is docs/writing-plugins/api.md, which a test holds to what is written here.
    module Names
      # Where the core is
      ROOT = Pathname(__dir__).join("../../..").expand_path

      # The constants of the core that a plugin may name, beside all that lib/htmseek/plugin_api defines
      # (Htmseek::Facet, Htmseek::Document, ...). All below these are meant too.
      PUBLIC = %w[Htmseek::Search Htmseek::Library Htmseek::Adopting Htmseek::Http Htmseek::Contracts].freeze
      # The same, but not what is below them
      ALONE  = %w[Htmseek Htmseek::PluginController Htmseek::Settings].freeze
      # What the module Htmseek itself may be asked
      CALLS  = %w[register].freeze
      # What leads to a database, HTM's or the application's
      DATABASES = %w[HTM Sequel ActiveRecord PG SQLite3].freeze
      # The one file of the core that a script may import; its head says what each name is
      SCRIPT = "/js/plugin.js"
      # What that file exports
      SCRIPT_NAMES = %w[ARTICLE FIELD INK SPAN asView capital count day fit h href list plural queryOf tipped].freeze
      # The core's own tables. A text or a symbol that says one of these names it, wherever: nothing else is called so.
      # A test with a database holds the list to the tables that are there
      CORE_TABLES = %w[htmseek_collections htmseek_documents htmseek_enrichments htmseek_filings htmseek_links htmseek_listings htmseek_pieces htmseek_readings
                       htmseek_refusals htmseek_relations htmseek_runs htmseek_schema_migrations htmseek_settings htmseek_sources htmseek_tries htmseek_versions].freeze
      # One of them, or the sequence of its numbers, as a whole word: not htmseek_shed, and not htmseek_documents_of_mine
      OWN_TABLE = /(?<![A-Za-z0-9_])(?:#{CORE_TABLES.join("|")})(?:_id_seq)?(?![A-Za-z0-9_])/
      # HTM's tables and the application's. Their names are common words, so only a statement names them
      TABLES = %w[authority_records entities entity_aliases entity_identifiers file_sources namespace_domains node_entities node_links node_relationships
                  node_tags nodes profile_entries recall_logs robot_nodes robots schema_migrations step_failures tags vocabulary_terms
                  ar_internal_metadata articles feed_articles feed_runs feeds import_queues sessions users].freeze
      # In a statement: one of those, or anything with the core's prefix, which a later version may have
      TABLE = /"?(?<table>#{TABLES.join("|")}|htmseek_[a-z0-9_]+)"?(?![A-Za-z0-9_])/
      # What follows a table in a statement
      NEXT  = /where|join|inner|left|right|full|cross|natural|order|group|having|limit|offset|union|except|intersect|returning|for|on|using|set|values/
      # The table is the last word, or another name for it and then the statement goes on. In a sentence, words follow
      ENDS  = /(?=\s*(?:(?:as\s+)?(?!(?:#{NEXT})\b)[a-z_][a-z0-9_]*\s*)?(?:\z|[;),]|(?:#{NEXT})\b))/
      # What reads as a statement on a table, not as a sentence: "Could not update feeds" has no set, "Create a list of
      # names from articles" no select, and after "from feeds you trust" no statement goes on
      STATEMENTS = [
        /\bselect\b(?<list>.*?)\bfrom\s+#{TABLE}#{ENDS}/im,
        /\binsert\s+into\s+#{TABLE}\s*(?:\(|values\b|select\b|default\b)/im,
        /\bdelete\s+from\s+#{TABLE}#{ENDS}/im,
        /\bupdate\s+#{TABLE}\s+set\b/im,
        /\b(?:select|update|delete)\b.*?\bjoin\s+#{TABLE}\s+(?:(?:as\s+)?[a-z_][a-z0-9_]*\s+)?(?:on|using)\b/im,
        /\b(?:create|drop|alter|truncate)\s+table\s+(?:if\s+(?:not\s+)?exists\s+)?(?:only\s+)?#{TABLE}/im
      ].freeze
      # What is selected, when it is words and nothing else: "Select a tag from tags"
      WORDS = /\A\s*(?!(?:distinct|all)\b)[a-z']+(?:[\s.:;!?-]+[a-z']+)+\s*\z/i
      # Where the tests for HTMseek with the plugin installed are (Contracts::Installed), from the plugin's folder or from that of its tests
      INSTALLED = %r{\A(?:test/)?installed/}
      # What a script of the tests may import beside the files: what Node brings
      BUILT_IN = /\Anode:/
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
        # Without the tests for HTMseek with the plugin installed: they may name what is not public (Contracts::Installed)
        #
        # @param folder [Pathname]
        # @param files [String] a pattern below it
        # @return [Read] of all its Ruby files
        def read(folder, files = "**/*.{rb,rake}")
          folder.glob(files).reject { it.relative_path_from(folder).to_s.match?(INSTALLED) }.sort.sum(Read.none) { Reader.new(it.relative_path_from(folder).to_s).read(it.read) }
        end

        # @param folder [Pathname] of a plugin
        # @param tests [Pathname, nil] of its own tests, when they are elsewhere
        # @return [Read] of both: what the tests define is the plugin's own too
        def told(folder, tests = nil) = read(folder) + (tests && !inside?(tests, folder) ? read(tests) : Read.none)

        # @return [Boolean] whether the path is the folder or below it
        def inside?(path, folder) = path.cleanpath.to_s.then { it == folder.cleanpath.to_s || it.start_with?("#{folder.cleanpath}/") }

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
          read.texts.filter_map { |text| table_in(text.text)&.then { "#{it} (#{text.file}:#{text.line})" } }
        end

        # @param text [String]
        # @return [String, nil] the table of the core that it names, or the one of anybody else that it is a statement on
        def table_in(text) = text[OWN_TABLE] || STATEMENTS.lazy.filter_map { stated(text, it) }.first

        # @param shape [Regexp] one of STATEMENTS
        # @return [String, nil] the table, unless what is selected is plain words
        def stated(text, shape)
          text.to_enum(:scan, shape).lazy.map { Regexp.last_match }.find { !it.names.include?("list") || !it[:list].match?(WORDS) }&.[](:table)
        end

        # @param source [String] of a script
        # @return [Array<String>] what it imports; "import(...)" for what is not written out
        def imports(source)
          source.to_enum(:scan, IMPORT).filter_map { Regexp.last_match.then { it[:from] || it[:bare] || it[:late] || (it[:unsaid] && "import(...)") } }
        end

        # A plugin's files are served below /plugins/<its name>, from public/plugins/<its name>. A path that is
        # written from where the script is has to stay there: ../../js/ui.js is the core's
        #
        # @param address [String] what a script imports
        # @param from [Pathname] the script
        # @param folder [Pathname] of the plugin
        # @param name [String] of the plugin, see name_of
        # @param tests [Pathname, nil] of its tests, whose scripts may import each other, the plugin's and Node's
        # @return [Boolean] whether it is the core's file for plugins, or one of the plugin's own
        def own_script?(address, from:, folder:, tests: nil, name: name_of(folder))
          served = folder.join("public/plugins", name)
          return true if address == SCRIPT || address.start_with?("/plugins/#{name}/")
          return tests && inside?(from, tests) && address.match?(BUILT_IN) unless address.start_with?("./", "../")

          target = from.dirname.join(address).cleanpath
          inside?(target, served) || (!inside?(target, folder.join("public")) && [ folder, tests ].compact.any? { inside?(target, it) })
        end

        # The name that a plugin registers under without "htmseek-", which is where its files are served. The folder
        # does not tell: Bundler names that of a gem from a repository htmseek-<name>-<revision>.
        #
        # @param folder [Pathname] of a plugin
        # @return [String] by its entry file, lib/htmseek-<name>.rb; as the folder is named when it has none
        def name_of(folder) = folder.glob("lib/htmseek-*.rb").min&.then { it.basename(".rb").to_s.delete_prefix("htmseek-") } || folder.basename.to_s

        # @param folder [Pathname] of a plugin
        # @param tests [Pathname, nil] of its own tests
        # @param name [String] of the plugin, see name_of
        # @return [Array<String>] what its scripts import and may not
        def scripts(folder, tests = nil, name: name_of(folder))
          [ folder, *tests ].uniq.flat_map do |place|
            place.glob("**/*.{js,mjs}").sort.flat_map do |file|
              imports(file.read).reject { own_script?(it, from: file, folder:, tests:, name:) }.map { "#{it} (#{file.relative_path_from(place)})" }
            end
          end
        end
      end

      # @return [Pathname, nil] where the plugin's own tests are, when the test says so
      def tests = nil

      # @return [String] the name of the plugin; a test that knows better says so
      def plugin_name = Names.name_of(folder)

      def test_it_names_no_constant_of_the_core_that_is_not_public
        assert_empty Names.forbidden(Names.told(folder, tests)), "these are the core's own and may change; docs/writing-plugins/api.md lists what a plugin may call"
      end

      def test_it_names_nothing_that_leads_to_a_database
        assert_empty Names.databases(Names.told(folder, tests)), "a plugin sees no database; Htmseek::Search, Htmseek::Library and Htmseek::Adopting read and write for it"
      end

      def test_it_asks_the_module_and_the_settings_only_what_is_public
        assert_empty Names.calls(Names.told(folder, tests)), "of the module Htmseek a plugin calls register, and of the settings it reads a section of its own"
      end

      def test_it_names_no_table_that_is_not_its_own
        assert_empty Names.tables(Names.told(folder, tests)), "these name a table of the core, or read as a statement on a table of HTM or of the application"
      end

      def test_its_scripts_import_only_the_file_for_plugins
        assert_empty Names.scripts(folder, tests, name: plugin_name), "a script imports #{SCRIPT} and files of its own, and nothing else of the core"
      end
    end
  end
end
