# frozen_string_literal: true

require "open3"
require "rbconfig"
require_relative "plugin_helper"
require "sequel"
require "fileutils"

# That a contract finds what is wrong: each is tried on something broken
module BrokenThings
  include PluginFixtures

  Contracts = Htmseek::Contracts

  # @param contract [Module]
  # @yieldreturn [Hash{Symbol => Proc}] the methods that the contract's test supplies, made anew for every test
  # @return [Array<Symbol>] its tests that fail
  def failing(contract, &subject)
    contract.instance_methods.grep(/\Atest_/).sort.select { |test| fails?(bench(contract, subject.call), test) }
  end

  def bench(contract, subject)
    Class.new { include Minitest::Assertions, contract; attr_accessor :assertions }.new.tap do |bench|
      bench.assertions = 0
      subject.each { |name, answer| bench.define_singleton_method(name, &answer) }
    end
  end

  def fails?(bench, test)
    bench.public_send(test)
    false
  rescue Minitest::Assertion, StandardError, Contracts::Forbidden
    true
  end
end

class RefusingTest < Minitest::Test
  include PluginFixtures

  Contracts = Htmseek::Contracts

  # Something that can be refused
  class Way
    def self.open(word, loud: false) = loud ? word.upcase : word
  end

  def refusing(&) = Contracts.refusing([ [ Way, :open ] ], "the way", &)

  def quiet_thread
    Thread.new do
      Thread.current.report_on_exception = false
      yield
    end
  end

  def test_what_the_block_does_is_refused_also_in_a_thread_of_its_own_and_when_it_hides_it
    [ -> { Way.open("a") }, -> { quiet_thread { Way.open("a") rescue nil }.join }, -> { Way.open("a") rescue nil } ].each do |block| # rubocop:disable Style/RescueModifier
      assert_equal "it used the way", assert_raises(Contracts::Forbidden) { refusing { block.call } }.message
    end
  end

  def test_a_thread_that_was_there_before_goes_on
    asked, told = Queue.new, Queue.new
    thread      = Thread.new { told << Way.open(asked.pop, loud: true) }

    assert_equal "A", refusing { (asked << "a") && told.pop }
  ensure
    thread.join
  end

  # A folder and a link to it, whatever the temp folder of the machine is
  #
  # @yieldparam real [String] where it is, behind no link
  # @yieldparam link [String]
  def linked
    Dir.mktmpdir do |base|
      real = File.join(File.realpath(base), "real").tap { Dir.mkdir(it) }
      yield real, File.join(base, "link").tap { File.symlink(real, it) }
    end
  end

  # A plugin's worker that waits for work, and is only told what to do
  #
  # @param file [String] where its code is written, and loaded from
  # @param name [String] of its module
  # @return [Module]
  def worker(file, name = "PluginWorker")
    File.write(file, <<~WORKER)
      module #{name}
        def self.start(asked, way) = Thread.new { asked.pop && way.open("a") }.tap { it.report_on_exception = false }
      end
    WORKER
    load file
    Object.const_get(name)
  end

  # @param plugin [Module] see #worker; its thread is there before the block
  # @param code [Array<String>] the plugin folders
  def assert_worker_refused(plugin, code:)
    asked  = Queue.new
    thread = plugin.start(asked, Way)

    assert_raises(Contracts::Forbidden) do
      Contracts.refusing([ [ Way, :open ] ], "the way", code:) { (asked << true) && thread.join }
    end
  end

  def test_a_thread_of_a_plugin_that_was_there_before_is_refused
    file_with("", name: "worker.rb") { |file| assert_worker_refused(worker(file), code: [ File.dirname(file) ]) }
  end

  def test_it_is_refused_when_its_folder_is_a_link_and_named_by_the_link
    linked { |_real, link| assert_worker_refused(worker(File.join(link, "worker.rb"), "LinkedWorker"), code: [ link ]) }
  end

  def test_it_is_refused_when_the_folder_is_named_by_a_link_and_the_code_was_loaded_from_where_it_is
    linked { |real, link| assert_worker_refused(worker(File.join(real, "worker.rb"), "RealWorker"), code: [ link ]) }
  end

  def test_it_is_refused_when_the_code_was_loaded_through_a_link_and_the_folder_is_named_by_where_it_is
    linked { |real, link| assert_worker_refused(worker(File.join(link, "worker.rb"), "ThroughLinkWorker"), code: [ real ]) }
  end

  def test_a_folder_that_is_not_there_or_a_link_to_nowhere_refuses_nobody_else
    linked do |_real, link|
      dangling = File.join(File.dirname(link), "dangling").tap { File.symlink("/nowhere/at/all", it) }
      asked    = Queue.new
      told     = Queue.new
      thread   = Thread.new { told << Way.open(asked.pop) }

      assert_equal "a", Contracts.refusing([ [ Way, :open ] ], "the way", code: [ "/nowhere/plugins", dangling ]) { (asked << "a") && told.pop }
      thread.join
    end
  end

  # A plugin that is worked on in another checkout: with bootsnap its files are named through the link
  def test_it_is_refused_when_the_plugin_is_a_link_in_a_plain_folder_of_plugins
    linked do |real, _link|
      plugins = File.join(File.dirname(real), "plugins").tap { Dir.mkdir(it) }
      File.symlink(real, File.join(plugins, "ext"))

      assert_worker_refused(worker(File.join(plugins, "ext/worker.rb"), "LinkedPluginWorker"), code: [ plugins ])
    end
  end

  def test_it_is_refused_when_its_file_was_loaded_through_a_link_and_is_gone_since
    linked do |_real, link|
      file   = File.join(link, "worker.rb")
      plugin = worker(file, "GoneWorker")
      File.delete(file)

      assert_worker_refused(plugin, code: [ link ])
    end
  end

  def test_a_folder_that_names_nothing_or_everything_is_said_when_the_block_opens
    [ nil, "", "/", "/tmp/..", "~nobody-of-that-name/plugins", "plug\0ins" ].each do |folder|
      error = assert_raises(Contracts::NoFolder) { Contracts.refusing([ [ Way, :open ] ], "the way", code: [ folder ]) { flunk "the block was run" } }

      assert_includes error.message, "#{folder.inspect} names no folder of plugins"
    end
  end

  def test_a_folder_is_named_from_the_root_as_it_was_given
    linked do |real, link|
      assert_equal [ Pathname(link), Pathname(link), Pathname(real) ], [ link, Pathname(link), "#{real}/lib/.." ].map { Contracts.folder(it) }
      assert_equal Pathname(real).join("plugins"), Dir.chdir(real) { Contracts.folder("plugins") }
    end
  end

  def test_the_plugins_of_a_folder_are_its_folders_also_those_that_are_links
    linked do |real, link|
      File.write(File.join(real, "README"), "")
      there = %w[one two].map { Pathname(link).join(it).tap(&:mkpath) }
      there << Pathname(link).join("ext").tap { it.make_symlink(File.dirname(real)) }

      assert_equal there.sort, Contracts.plugins_in(Pathname(link)).sort
      assert_empty [ "/nowhere/plugins", File.join(real, "README") ].flat_map { Contracts.plugins_in(Pathname(it)) }
    end
  end

  def test_a_path_has_the_name_it_was_given_and_that_of_where_it_is
    linked do |real, link|
      assert_equal [ [ link, real ], [ real ], [ "/nowhere/plugins" ] ], [ link, real, "/nowhere/plugins" ].map { Contracts.names(it) }
    end
  end

  def test_the_folders_are_resolved_when_the_others_are_noted_not_at_every_question
    linked do |real, link|
      elsewhere = File.realpath(Dir.mktmpdir)
      File.symlink(elsewhere, File.join(real, "ext"))
      others = Contracts::Others.new(threads: [], code: [ link, Pathname(link), "/nowhere/plugins" ])

      assert_equal [ "#{link}/", "#{real}/", "/nowhere/plugins/", "#{link}/ext/", "#{elsewhere}/" ], others.code
    ensure
      FileUtils.rm_rf(elsewhere)
    end
  end

  # Ruby alone names a file by where it is, with bootsnap by how it was loaded: both are a plugin's
  def test_a_file_is_a_plugins_by_whatever_links_it_and_the_folder_are_named
    linked do |real, link|
      files = [ real, link ].map { File.join(it, "lib/worker.rb") }.each { FileUtils.mkdir_p(File.dirname(it)) && File.write(it, "") }

      [ real, link ].each do |folder|
        others = Contracts::Others.new(threads: [], code: [ folder ])

        assert_equal [ true, true, false, false, false ], [ *files, "#{real}.rb", __FILE__, nil ].map { others.ours?(it) }
      end
    end
  end

  def test_a_file_is_resolved_once_for_a_block
    linked do |_real, link|
      others  = Contracts::Others.new(threads: [], code: [ link ])
      files   = [ File.join(link, "worker.rb").tap { File.write(it, "") }, "#{link}.rb" ]
      asked   = []
      resolve = Htmseek::Plugins.method(:real)

      Htmseek::Plugins.stub(:real, ->(path) { asked.push(path) && resolve.call(path) }) { 3.times { files.each { others.ours?(it) } } }

      assert_equal files, asked
      assert_equal files.zip([ true, false ]).to_h, others.known
    end
  end

  def test_an_error_made_of_the_refusal_hides_nothing
    assert_raises(Contracts::Forbidden) do
      refusing do
        Way.open("a")
      rescue Exception # rubocop:disable Lint/RescueException
        raise Htmseek::Unavailable
      end
    end
    assert_raises(Htmseek::Unavailable) { refusing { raise Htmseek::Unavailable } }
  end
end

class SourceContractTest < Minitest::Test
  include BrokenThings

  # The contract's failures for a source with two documents that has the methods of the block instead of its own
  def broken(&changes) = failing(Contracts::Source) { subject(&changes) }

  def subject(&changes)
    listed = Class.new(source_class("waves")) do
      class << self; attr_accessor :texts, :down; end
      def self.check(where) = where == "bad" ? [ "That is bad" ] : []
      def texts = self.class.texts
      def list = self.class.down ? raise(Htmseek::Unavailable) : Htmseek::Listing.new(entries: texts.map { |key, text| Htmseek::Entry.new(key:, stamp: text) }, complete: true)
      def fetch(entry) = Htmseek::Document.new(title: "Title", text: texts.fetch(entry.key) { raise Htmseek::Gone })
    end
    listed = Class.new(listed, &changes) if changes
    listed.texts = { "a" => "about a", "b" => "about b" }
    { source: -> { listed.new(attached(where: "good")) }, bad_where: -> { "bad" }, facets: -> { [] }, vocabularies: -> { [] },
      down!: -> { listed.down = true }, edit!: -> { listed.texts = listed.texts.merge("a" => "edited") }, vanish!: -> { listed.texts = listed.texts.except("a") } }
  end

  def document(**) = Htmseek::Document.new(title: "A", text: "a", **)

  def test_a_source_that_keeps_it_passes = assert_empty(broken)

  # It finds the documents all the same, so only the contract can tell
  def test_a_source_that_asks_a_database
    database = Sequel.mock
    list, fetch, check = %i[list fetch check].map { |name| broken_by_asking(database, name) }

    assert_includes list, :test_source_lists_every_document_under_a_key_of_its_own
    assert_includes list, :test_source_that_is_down_is_unavailable
    assert_includes fetch, :test_source_fetches_documents_with_title_and_text
    assert_equal %i[test_source_checks_a_place_in_words_and_without_network], check
  ensure
    Sequel.synchronize { Sequel::DATABASES.delete(database) }
  end

  def broken_by_asking(database, name)
    ask = Module.new { define_method(name) { |*given| database[:nodes].all && super(*given) } }
    broken { (name == :check ? singleton_class : self).prepend(ask) }
  end

  def test_a_source_that_connects_in_check
    assert_equal %i[test_source_checks_a_place_in_words_and_without_network], broken { def self.check(_where) = TCPSocket.new("localhost", 1) }
  end

  def test_a_source_that_hides_that_it_connects_in_check
    found = broken do
      def self.check(where)
        TCPSocket.new("localhost", 1)
      rescue Exception # rubocop:disable Lint/RescueException
        where == "bad" ? [ "That is bad" ] : []
      end
    end

    assert_equal %i[test_source_checks_a_place_in_words_and_without_network], found
  end

  def test_a_source_with_stamps_that_never_agree
    found = broken { def list = super.then { |listing| listing.with(entries: listing.entries.map { it.with(stamp: rand.to_s) }) } }

    assert_equal %i[test_source_listed_twice_has_nothing_to_read_again], found
  end

  def test_a_source_whose_stamp_does_not_tell_of_an_edit
    found = broken { def list = super.then { |listing| listing.with(entries: listing.entries.map { it.with(stamp: "always") }) } }

    assert_equal %i[test_source_tells_of_an_edited_document], found
  end

  def test_a_source_that_still_gives_the_old_text
    found = broken { def fetch(entry) = super.with(text: "about #{entry.key}") }

    assert_equal %i[test_source_tells_of_an_edited_document], found
  end

  def test_a_source_that_invents_what_is_gone
    found = broken { def fetch(entry) = texts[entry.key] ? super : Htmseek::Document.new(title: "Not found", text: "404") }

    assert_equal %i[test_source_tells_of_a_vanished_document], found
  end

  def test_a_source_that_says_itself_what_is_gone_need_not_raise
    found = broken do
      def list = super.then { |listing| listing.with(entries: listing.entries + (%w[a b] - texts.keys).map { Htmseek::Entry.new(key: it, gone: true) }) }
      def fetch(entry) = texts[entry.key] ? super : raise("not asked")
    end

    assert_empty found
  end

  def test_a_source_that_fetches_one_document_for_every_entry
    found = broken { def fetch(_entry) = Htmseek::Document.new(title: "Title", text: texts.values.first) }

    assert_includes found, :test_source_fetches_the_document_of_the_entry
  end

  def test_a_source_with_facets_nobody_declared
    assert_equal %i[test_source_fills_only_declared_facets_with_values_of_their_type], broken { def fetch(entry) = super.with(facets: { "x" => 1 }) }
  end

  def test_a_source_with_terms_of_a_vocabulary_nobody_declared
    found = broken { def fetch(entry) = super.with(terms: [ Htmseek::Term.new(vocabulary: "x", code: "1", name: "X") ]) }

        assert_equal %i[test_source_names_only_declared_vocabularies], found
    end

  # The contract's failures for a source whose entries all have that note, and that lists one more, in doubt
  def with_entries(doubt:, note: nil)
    broken do
      define_method(:list) { super().then { |all| all.with(entries: all.entries.map { it.with(note:) } + [ Htmseek::Entry.new(key: "c", doubt:) ]) } }
    end
  end

  def test_a_source_with_a_note_or_a_doubt_that_cannot_be_kept
    long = broken { def fetch(entry) = super.with(note: "x" * 3000) }

    [ with_entries(note: { etag: "x" }, doubt: "it was slow"), with_entries(doubt: ""), long ].each { assert_equal %i[test_source_gives_notes_and_doubts_that_can_be_kept], it }
  end

  def test_a_source_may_give_notes_and_doubts = assert_empty(with_entries(note: { "etag" => "x" }, doubt: "it was slow") + broken { def fetch(entry) = super.with(note: "x") })
end

class EnricherContractTest < Minitest::Test
  include BrokenThings

  # The contract's failures for an enricher that answers what the block does
  def broken(&answer)
    enricher = enricher_class("x")
    enricher.define_method(:call) { |_stored_list| answer.call }
    stored   = Htmseek::Stored.new(id: 1, kind: "x", key: "a", title: "A", text: "a")
    declared = [ facet("year", :number) ]
    failing(Contracts::Enricher) { { enricher: -> { enricher.new }, stored_list: -> { [ stored ] }, facets: -> { declared }, vocabularies: -> { [] } } }
  end

  def test_an_enricher_that_keeps_it_passes = assert_empty(broken { { 1 => Htmseek::Enrichment.new(facets: { "year" => 2024 }) } })

  def test_an_enricher_that_answers_for_others
    assert_equal %i[test_enricher_answers_one_document_and_a_full_batch], broken { { 99 => :later } }
  end

  def test_an_enricher_with_facets_that_are_not_declared_or_do_not_fit
    [ { "x" => 1 }, { "year" => "2024" }, { year: 2024 } ].each do |facets|
      assert_equal %i[test_enricher_fills_only_declared_facets_with_values_of_their_type], broken { { 1 => Htmseek::Enrichment.new(facets:) } }, facets.inspect
    end
  end

  def test_an_enricher_with_terms_of_a_vocabulary_nobody_declared
    found = broken { { 1 => Htmseek::Enrichment.new(terms: [ Htmseek::Term.new(vocabulary: "x", code: "1", name: "X") ]) } }

    assert_equal %i[test_enricher_names_only_declared_vocabularies], found
  end
end

class OtherContractsTest < Minitest::Test
  include BrokenThings

  def test_a_facet_whose_values_are_of_another_type
    facets = [ facet("year", :number) ]
    broken = Htmseek::Document.new(title: "A", text: "a", facets: { "year" => "2024" })

    assert_equal %i[test_facets_give_values_of_their_type], failing(Contracts::Facets) { { facets: -> { facets }, documents: -> { [ broken ] } } }
  end

  def test_a_view_without_mount_and_with_another_plugin_s_name
    views = [ view("other.x") ]
    file_with("// export function mount() {}", name: "x.js") do |file|
      assert_equal %i[test_assets_are_all_below_the_plugin_s_own_name test_views_are_named_after_the_plugin test_views_have_a_script_that_exports_mount],
                   failing(Contracts::Views) { { views: -> { views }, assets: -> { Pathname(file).dirname }, plugin_name: -> { "sea" } } }.sort
    end
  end

  def test_a_setting_without_help
    file_with("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: integer, default: 1 } }\n") do |file|
      assert_equal %i[test_settings_explain_every_key], failing(Contracts::Settings) { { settings_file: -> { file } } }
    end
  end

  def vocabulary(**given) = Htmseek::Vocabulary.new(name: "beds", title: "Beds", **given)

  def test_a_vocabulary_that_is_sound_passes_and_each_fault_is_found
    term   = ->(**given) { Htmseek::Term.new(vocabulary: "beds", code: "N", name: "North", **given) }
    broken = ->(vocabularies, terms = []) { failing(Contracts::Vocabulary) { { vocabularies: -> { vocabularies }, terms: -> { terms } } } }

    assert_empty broken.call([ vocabulary(prefix: "beds", open: true, address: "https://x.example/%s") ], [ term.call ])
    assert_equal %i[test_vocabularies_are_named_once_and_say_what_a_term_is], broken.call([ vocabulary, vocabulary(title: " ") ])
    assert_equal %i[test_vocabularies_explain_a_code_where_the_address_has_it], broken.call([ vocabulary(address: "https://x.example/") ])
    assert_equal %i[test_vocabularies_keep_their_tags_apart], broken.call([ vocabulary(prefix: "Beds") ])
    assert_equal %i[test_vocabularies_are_open_only_with_a_prefix], broken.call([ vocabulary(open: true) ])
    assert_equal [ %i[test_vocabularies_have_terms_with_a_code_and_a_name] ] * 2, [ term.call(vocabulary: "x"), term.call(code: "") ].map { broken.call([ vocabulary ], [ it ]) }
  end

  def test_tables_that_are_sound_pass_and_each_fault_is_found
    Dir.mktmpdir do |folder|
      broken = ->(prefix, files) do
        FileUtils.rm_rf(Dir.glob("#{folder}/*"))
        files.each { |name, text| File.write(File.join(folder, name), text) }
        failing(Contracts::Tables) { { tables: -> { [ Htmseek::Tables.new(prefix:, migrations: Pathname(folder)) ] } } }
      end

      assert_empty broken.call("sea", "00001_create_sea_fish.rb" => "create_table(:sea_fish) do\nend", "00002_more.rb" => "create_table? :sea_shells")
      assert_equal %i[test_tables_have_a_prefix_of_their_own], broken.call("htmseek_sea", "00001_a.rb" => "create_table(:htmseek_sea_fish)")
      assert_equal %i[test_tables_have_migrations_that_are_numbered_once], broken.call("sea", {})
      assert_equal %i[test_tables_have_migrations_that_are_numbered_once], broken.call("sea", "00001_a.rb" => "", "00001_b.rb" => "")
      assert_equal %i[test_tables_have_migrations_that_are_numbered_once], broken.call("sea", "fish.rb" => "")
      assert_equal %i[test_tables_are_all_named_with_the_prefix], broken.call("sea", "00001_a.rb" => "create_table(:seaside)")
    end
  end

  def test_a_colour_in_a_domain
    assert_match Contracts::Domain::COLOUR, domain(questions: [ "#338ced" ]).inspect
    refute_match Contracts::Domain::COLOUR, domain.inspect
  end
end

class RefusingTest < Minitest::Test
  Contracts = Htmseek::Contracts

  def open_door = Class.new { def self.db = :open }

  # @return [Object] what the block returns, or why it was refused
  def said_by
    yield
  rescue Contracts::Forbidden => e
    e.message
  end

  def test_what_is_refused_raises_and_works_again_afterwards
    door = open_door

    assert_raises(Contracts::Forbidden) { Contracts.refusing([ [ door, :db ] ], "the door") { door.db } }
    assert_equal :open, door.db
  end

  def test_the_refusal_is_no_ordinary_error_and_cannot_be_hidden
    door = open_door

    refute_operator Contracts::Forbidden, :<, StandardError
    assert_raises(Contracts::Forbidden) do
      Contracts.refusing([ [ door, :db ] ], "the door") do
        door.db
      rescue Exception # rubocop:disable Lint/RescueException
        :hidden
      end
    end
  end

  def test_a_database_that_is_connected_already_is_out_of_reach_for_models_too
    database = Sequel.mock
    model    = Class.new(Sequel::Model(database[:nodes]))

    [ -> { database[:nodes].insert(a: 1) }, -> { model.dataset.update(a: 1) }, -> { database.run("DELETE FROM nodes") }, -> { Sequel.connect("mock://x") } ].each do |use|
      assert_raises(Contracts::Forbidden) { Contracts.without_memory { use.call } }
    end
    assert_empty database.sqls.grep(/INSERT|UPDATE|DELETE/)
  ensure
    Sequel.synchronize { Sequel::DATABASES.delete(database) }
  end

  def test_what_leaves_it_alone_gets_its_answer = assert_equal(3, Contracts.refusing([ [ open_door, :db ] ], "the door") { 3 })

  # htm as a gem from a folder (Gemfile.local, HTMSEEK_HTM_PATH): Bundler reads its gemspec, which requires its
  # version, and that leaves the constant HTM with nothing in it. A test that loads no htm meets it so
  def test_the_ways_of_htm_are_named_also_when_only_its_constant_is_there
    assert_equal [ [ bare = Class.new, :new ], [ bare, :db ] ], Contracts.htm_ways(bare)
    assert_empty Contracts.htm_ways(nil)
  end

  def test_a_way_that_is_not_there_yet_does_not_stop_the_block_is_refused_in_it_and_is_no_method_after_it
    bare = Class.new

    assert_equal 3, Contracts.refusing(Contracts.htm_ways(bare), "a database") { 3 }
    assert_raises(NoMethodError) { bare.db }
    assert_raises(Contracts::Forbidden) { Contracts.refusing(Contracts.htm_ways(bare), "a database") { bare.db } }
    assert_raises(NoMethodError) { bare.db }
  end

  def test_a_way_that_comes_to_be_inside_the_block_is_refused_and_works_afterwards
    bare = Class.new

    assert_raises(Contracts::Forbidden) do
      Contracts.refusing(Contracts.htm_ways(bare), "a database") do
        bare.define_singleton_method(:db) { :open } # as when htm is loaded now
        bare.db
      end
    end
    assert_equal :open, bare.db
    assert_raises(Contracts::Forbidden) { Contracts.refusing(Contracts.htm_ways(bare), "a database") { bare.db } } # in a second block as well
    assert_equal :open, bare.db
  end

  # A thread of the outer block is there before the inner one opens: that one lets it go on, and the outer one does not
  def test_a_way_that_came_later_is_refused_by_every_open_block_and_not_only_by_the_innermost
    [ bare = Class.new, open_door ].each do |door|
      asked, told = Queue.new, Queue.new
      ways = [ [ door, :db ] ]
      assert_raises(Contracts::Forbidden) do
        Contracts.refusing(ways, "the outer door") do
          door.define_singleton_method(:db) { :open } if door.equal?(bare)
          thread = Thread.new { asked.pop && told.push(said_by { door.db }) }
          Contracts.refusing(ways, "the inner door") { (asked << true) && assert_equal("it used the outer door", told.pop(timeout: 10)) }
          thread.join
        end
      end
    end
  end

  # As in a plugin's own tests, which load no application: a process of its own
  def test_a_library_that_is_loaded_inside_the_block_opens_no_database_either
    env = ENV.keys.grep(/\AHTM_/).to_h { [ it, nil ] } # those of this run name another database
             .merge("HTM_DATABASE__URL" => "postgresql://localhost:1/htm_development", "HTM_ENV" => "development", "RAILS_ENV" => nil)
    { "htm" => "HTM::SequelConfig.establish_connection!", "sequel" => %(Sequel.connect("postgres://localhost:1/x")), "pg" => %(PG.connect("postgres://localhost:1/x")),
      "sqlite3" => %(SQLite3::Database.new(":memory:")) }.each do |library, use|
      code = %(require "htmseek/contracts"; begin; Htmseek::Contracts.without_memory { require "#{library}"; #{use} }; rescue Htmseek::Contracts::Forbidden => e; print e.message; end)
      said, = Open3.capture2e(env, RbConfig.ruby, "-rbundler/setup", "-I", Htmseek::Plugins::APP_ROOT.join("lib").to_s, "-e", code)

      assert_equal "it used a database", said, library
    end
  end

  def test_a_driver_that_is_not_there_is_passed_over = assert_equal(%w[pg], Contracts.load_drivers(%w[no_driver_of_this_name pg]))

  def test_a_way_that_came_later_is_open_to_the_threads_that_were_there_before
    bare  = Class.new
    asked = Queue.new
    told  = Queue.new
    Thread.new { asked.pop && told.push(bare.db) }.tap do |thread|
      Contracts.refusing(Contracts.htm_ways(bare), "a database") do
        bare.define_singleton_method(:db) { :open }
        asked << true
        assert_equal :open, told.pop
      end
      thread.join
    end
  end
end

# What a browser module really exports
class ExportsTest < Minitest::Test
  def names(source) = Htmseek::Contracts::Exports.of(source)

  def test_every_way_to_export
    { "export function mount(el) {}" => %w[mount], "export async function mount(el) {}" => %w[mount], "export const mount = el => {};" => %w[mount],
      "function mount() {}\nexport { a, mount };" => %w[a mount], "export { draw as mount } from './x.js';" => %w[mount], "export class mount {}" => %w[mount],
      "export{mount}" => %w[mount], "export function* mount() {}" => %w[mount] }.each { |source, expected| assert_equal expected, names(source), source }
  end

  def test_what_only_looks_like_it
    [ "// export function mount() {}", "/* export { mount } */", "const x = 'export function mount() {}';", 'const x = "export { mount }";',
      "const x = `a ${ `export const mount = 1` } export { mount }`;", "const x = /export const mount/;", "x.export; function mount() {}",
      "export { mount as show };", "export function mounted() {}", "export function show() { const mount = 1; }", "export default mount;" ].each { |source| refute_includes names(source), "mount", source }
  end

  def test_what_comes_after_a_text_or_a_division_is_still_seen
    [ "const a = 'it\\'s'; export function mount() {}", "const a = b / c; export const mount = d / e;", "const a = \"//\"; export { mount };",
      "const r = /['\"`]/g; export { mount };" ].each { |source| assert_includes names(source), "mount", source }
  end

  def test_the_modules_of_the_application_can_be_read
    views = Htmseek::Plugins::APP_ROOT.glob("public/js/views/*.js")

    refute_empty views
    assert(views.all? { |file| names(file.read).include?("mount") })
  end
end
