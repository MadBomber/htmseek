# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# What the server sends of the graph, and the page to take away
class HtmseekExportTest < Minitest::Test
  include HtmseekRequests

  def graph   = @graph ||= HtmseekTestRows.dataset.graph
  def columns = Htmseek::Export.columns(graph)

  def test_there_is_one_id_label_and_topic_for_each_point
    size = graph[:points].size

    assert_equal [ size ] * 3, columns.values_at(:ids, :labels, :membership).map(&:size)
    assert_equal size, columns[:kinds].sum(&:last)
  end

  def test_columns_of_a_kind_are_in_the_order_of_its_points
    assert_equal %w[disease chemical gene], columns[:types]
    assert_equal [ [ "blood cancer" ], [], [] ], columns[:aliases]
    assert_equal %w[2024-03-01 2020-01-02], columns[:dates]
  end

  def test_abstracts_are_not_sent
    refute_includes JSON.generate(columns), "Abstract of"
  end

  def test_runs
    assert_equal [ [ "a", 2 ], [ "b", 1 ], [ "a", 1 ] ], Htmseek::Export.runs(%w[a a b a])
    assert_empty Htmseek::Export.runs([])
  end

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

  def teardown = forget_shelves

  def test_the_view_gets_json
    shelve(HtmseekTestRows.dataset)
    get at("/api/graph")

    assert_predicate last_response, :ok?
    assert_equal %w[aliases clusters dates ids kinds labels layers membership types weights], JSON.parse(last_response.body).keys.sort
  end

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
