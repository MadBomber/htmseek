# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# The graph of a search as a page to take away, and the scripts of the Graph tab
class HtmseekExportTest < Minitest::Test
  include HtmseekRequests

  Export = Htmseek::Export
  DRAWING = { query: "q=shade", total: 2, exact: true, documents: [ { id: 7, title: "</script>\\0 Ferns", date: nil } ], shared: [], left_out: 0, links: [], links_left_out: 0, suggestions: [ 1 ] }.freeze
  POINTS  = [ { id: 7, kind: "proposition", label: "no document" }, { id: 7, kind: "article", label: "Ferns", text: "Shade.", url: nil, facts: [ [ "Room", "hall" ] ] } ].freeze

  def data = Export.data(DRAWING, POINTS, title: "Garden", wording: "notes")
  def page = @page ||= Export.page(data)

  def test_it_has_what_is_drawn_and_what_is_known_about_the_documents
    assert_equal({ 7 => { text: "Shade.", facts: [ [ "Room", "hall" ] ] } }, data[:details])
    assert_equal [ "Garden", "notes", 2, nil ], data.values_at(:title, :wording, :total, :suggestions)
  end

  def test_the_page_has_everything_in_it
    assert_includes page, Htmseek::Core::DARK.css
    assert_includes page, Htmseek::Core::LIGHT.css, "for what is printed"
    refute_match(/__[A-Z_]+__/, page.gsub(%r{<script type="importmap">.*?</script>}m, ""))
    refute_match(/(?:src|href)="(?!data:)/, page, "nothing is fetched")
    assert_includes page, "default-src 'none'"
    assert_includes page, '<script type="application/json" id="kept">null</script>', "where public/js/graph/save.js writes"
  end

  def test_data_cannot_end_the_script_element
    inside = page[%r{<script type="application/json" id="drawing">(.*?)</script>}m, 1]

    assert_equal "</script>\\0 Ferns", JSON.parse(inside)["documents"].first["title"]
  end

  def test_every_script_that_is_imported_is_there_by_the_name_it_is_asked_for
    scripts = Export::Scripts.new
    asked   = scripts.texts.values.flat_map { |text| text.scan(%r{(?:\bfrom\s*|\bimport\s*\(?\s*)["'](htmseek/[^"']+)["']}).flatten }.uniq

    assert_operator asked.size, :>, 10
    assert_empty asked - scripts.texts.keys
    assert_equal scripts.texts.keys.sort, [ scripts.entry, *asked ].uniq.sort
    assert_empty scripts.texts.values.grep(%r{^(?:import|export)[^\n]*from\s*["']\.}), "a folder is known to none of them"
    assert_empty scripts.texts.keys.grep(/api|state|bus/), "nothing that asks a server"
    assert_equal scripts.texts.keys, JSON.parse(scripts.to_s)["imports"].keys
  end

  def test_it_is_another_version_when_a_script_is_another
    other = Struct.new(:to_s).new("{}")

    assert_equal Export.version, Export.version
    refute_equal Export.version, Export.version(other)
  end

  def teardown = forget_shelves

  def test_the_page_is_a_download
    shelve(HtmseekTestRows.dataset)
    get at("/export/graph.html")

    assert_predicate last_response, :ok?
    assert_match(/\Aattachment; filename="down-syndrome-research-graph.html"/, last_response["content-disposition"])
  end

  def test_the_scripts
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)

    output, status = Open3.capture2e("node", "--no-warnings", "--test", *%w[graph_test.mjs taken_graph_test.mjs].map { File.join(__dir__, it) })

    assert_predicate status, :success?, output
  end
end
