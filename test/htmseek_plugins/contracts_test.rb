# frozen_string_literal: true

require_relative "plugin_helper"

# That a contract finds what is wrong: each is tried on something broken
class ContractsTest < Minitest::Test
  include PluginFixtures

  Contracts = Htmseek::Contracts

  # @param contract [Module]
  # @param subject [Hash{Symbol => Proc}] the methods that the contract's test supplies
  # @return [Array<Symbol>] its tests that fail
  def failing(contract, **subject)
    contract.instance_methods.grep(/\Atest_/).sort.select { |test| fails?(bench(contract, subject), test) }
  end

  # @return [Object] a new one for every test, as Minitest does it
  def bench(contract, subject)
    Class.new { include Minitest::Assertions, contract; attr_accessor :assertions }.new.tap do |bench|
      bench.assertions = 0
      subject.each { |name, answer| bench.define_singleton_method(name, &answer) }
    end
  end

  def fails?(bench, test)
    bench.public_send(test)
    false
  rescue Minitest::Assertion, StandardError
    true
  end

  # A source with one document, and with the methods of the block instead of its own
  def broken_source(&changes)
    listed = Class.new(source_class("waves")) do
      def self.check(where) = where == "bad" ? [ "That is bad" ] : []
      def list = Htmseek::Listing.new(entries: [ Htmseek::Entry.new(key: "a", stamp: "1") ], complete: true)
      def fetch(_entry) = Htmseek::Document.new(title: "A", text: "a")
    end
    listed.class_eval(&changes) if changes
    { source: -> { @down ? Class.new(listed) { def list = raise(Htmseek::Unavailable) }.new(attached(where: "good")) : listed.new(attached(where: "good")) },
      bad_where: -> { "bad" }, facets: -> { [] }, down!: -> { @down = true } }
  end

  def test_a_source_that_keeps_it_passes = assert_empty(failing(Contracts::Source, **broken_source))

  def test_a_source_that_connects_in_check
    broken = broken_source { def self.check(_where) = TCPSocket.new("localhost", 1) }

    assert_equal %i[test_source_checks_a_place_in_words_and_without_network], failing(Contracts::Source, **broken)
  end

  def test_a_source_with_stamps_that_never_agree
    broken = broken_source { def list = Htmseek::Listing.new(entries: [ Htmseek::Entry.new(key: "a", stamp: rand.to_s) ], complete: true) }

    assert_equal %i[test_source_listed_twice_has_nothing_to_read_again], failing(Contracts::Source, **broken)
  end

  def test_a_source_with_facets_nobody_declared
    broken = broken_source { def fetch(_entry) = Htmseek::Document.new(title: "A", text: "a", facets: { "x" => 1 }) }

    assert_equal %i[test_source_fills_only_declared_facets_with_values_of_their_type], failing(Contracts::Source, **broken)
  end

  def test_an_enricher_that_answers_for_others
    broken = enricher_class("x", batch: 1)
    broken.define_method(:call) { |_| { 99 => :later } }
    stored = Htmseek::Stored.new(id: 1, kind: "x", key: "a", title: "A", text: "a")

    assert_equal %i[test_enricher_answers_one_document_and_a_full_batch], failing(Contracts::Enricher, enricher: -> { broken.new }, stored_list: -> { [ stored ] })
  end

  def test_a_facet_whose_values_are_of_another_type
    facets = [ facet("year", :number) ]
    broken = Htmseek::Document.new(title: "A", text: "a", facets: { "year" => "2024" })

    assert_equal %i[test_facets_give_values_of_their_type], failing(Contracts::Facets, facets: -> { facets }, documents: -> { [ broken ] })
  end

  def test_a_view_without_mount_and_with_another_plugin_s_name
    views = [ view("other.x") ]
    file_with("function mount() {}", name: "x.js") do |file|
      assert_equal %i[test_views_are_named_after_the_plugin test_views_have_a_script_that_exports_mount],
                   failing(Contracts::Views, views: -> { views }, assets: -> { Pathname(file).dirname }, plugin_name: -> { "sea" }).sort
    end
  end

  def test_every_way_to_export_mount_is_known
    exported = [ "export function mount(el) {}", "export async function mount(el) {}", "export const mount = el => {}", "export { a, mount };" ]

    assert(exported.all? { Contracts::Views::MOUNT.match?(it) })
  end

  def test_a_setting_without_help
    file_with("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: integer, default: 1 } }\n") do |file|
      assert_equal %i[test_settings_explain_every_key], failing(Contracts::Settings, settings_file: -> { file })
    end
  end

  def test_a_colour_in_a_domain
    assert_match Contracts::Domain::COLOUR, domain(questions: [ "#338ced" ]).inspect
    refute_match Contracts::Domain::COLOUR, domain.inspect
  end

  def test_htm_is_out_of_reach_when_it_is_there
    memory = Class.new { def self.db = :open }

    assert_raises(Contracts::Forbidden) { Contracts.without_memory(memory) { memory.db } }
    assert_equal :open, memory.db
  end
end
