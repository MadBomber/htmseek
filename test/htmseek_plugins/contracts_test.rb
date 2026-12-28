# frozen_string_literal: true

require_relative "plugin_helper"
require "sequel"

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

  # A plugin's worker that waits for work, and is only told what to do
  def test_a_thread_of_a_plugin_that_was_there_before_is_refused
    file_with(<<~WORKER, name: "worker.rb") do |file|
      module PluginWorker
        def self.start(asked, way) = Thread.new { asked.pop && way.open("a") }.tap { it.report_on_exception = false }
      end
    WORKER
      load file
      asked  = Queue.new
      worker = PluginWorker.start(asked, Way)

      assert_raises(Contracts::Forbidden) do
        Contracts.refusing([ [ Way, :open ] ], "the way", code: [ File.dirname(file) ]) { (asked << true) && worker.join }
      end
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
      assert_equal %i[test_views_are_named_after_the_plugin test_views_have_a_script_that_exports_mount],
                   failing(Contracts::Views) { { views: -> { views }, assets: -> { Pathname(file).dirname }, plugin_name: -> { "sea" } } }.sort
    end
  end

  def test_a_setting_without_help
    file_with("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: integer, default: 1 } }\n") do |file|
      assert_equal %i[test_settings_explain_every_key], failing(Contracts::Settings) { { settings_file: -> { file } } }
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
