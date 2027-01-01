# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# The graph of the whole collection as a page to take away, and the scripts of the Graph tab
class HtmseekExportTest < Minitest::Test
  include HtmseekRequests

  def graph = @graph ||= HtmseekTestRows.dataset.graph

  def test_the_page_brings_the_colours_of_a_theme
    page = Htmseek::Export.page(graph, title: "Sleep", database: "somewhere")

    assert_includes page, Htmseek::Core::DARK.css
    refute_includes page, Htmseek::Export::COLOURS
  end

  def test_the_page_has_the_data_and_the_name_of_the_database
    page = Htmseek::Export.page(graph, title: "Sleep", database: "somewhere", template: "<script>#{Htmseek::Graph::PLACEHOLDER}</script>")

    assert_equal "somewhere", JSON.parse(page[%r{<script>(.*)</script>}, 1])["database"]
    refute graph.key?(:database), "the kept graph is not changed"
  end

  Between = Struct.new(:from, :to)

  def among(*links, left_out: 0) = Link::Among.new(links:, left_out:)

  def test_links_between_documents_are_a_layer_of_lines_between_their_points
    points = [ { id: 4, kind: "proposition" }, { id: 4, kind: "article" }, { id: 9, kind: "article" } ]
    made   = Htmseek::Export.linked({ points:, layers: { tagged: [ 0, 1 ] } }, among(Between.new(4, 9), Between.new(4, 9), Between.new(9, 4), Between.new(4, 404), left_out: 5))

    assert_equal({ tagged: [ 0, 1 ], linked: [ 1, 2, 2, 1 ] }, made[:layers])
    assert_equal 5, made[:links_left_out]
    assert_equal [], Htmseek::Export.linked(graph, among)[:layers][:linked]
    refute graph[:layers].key?(:linked), "the kept graph is not changed"
  end

  def test_the_page_draws_a_graph_that_has_no_links_and_one_that_has
    template = File.read(Htmseek::Graph::TEMPLATE)

    assert_includes template, "linked:"
    assert_includes template, "data.layers[name] || []"
  end

  def teardown = forget_shelves

  def test_the_page_is_a_download
    shelve(HtmseekTestRows.dataset)
    get at("/export/graph.html")

    assert_predicate last_response, :ok?
    assert_match(/\Aattachment; filename="down-syndrome-research-graph.html"/, last_response["content-disposition"])
    refute_includes last_response.body, Htmseek::Graph::PLACEHOLDER
  end

  def test_the_scripts
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)

    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "graph_test.mjs"))

    assert_predicate status, :success?, output
  end
end
