require "test_helper"

class SearchHelperTest < ActionView::TestCase
  Named = Struct.new(:id, :name, :to_param)

  setup do
    @collection = Named.new(1, "Garden", "garden")
    @source     = Named.new(7, "Main shelf")
  end

  test "a number leads to the documents of the collection" do
    link = Nokogiri::HTML5.fragment(documents_link(1_234, @collection)).at("a")

    assert_equal [ "1,234", "/c/garden#/search/results", "Show the 1,234 documents of Garden" ], [ link.text, link["href"], link["aria-label"] ]
  end

  test "that of a source leads to what comes from it" do
    link = Nokogiri::HTML5.fragment(documents_link(2, @collection, source: @source)).at("a")

    assert_equal "/c/garden#/search/results?f=facet.source.7", link["href"]
    assert_equal [ "facet.source.7" ], Htmseek::Query.read(link["href"].split("?").last).filters.map(&:to_s)
  end

  test("nothing leads nowhere") { assert_equal "0", documents_link(0, @collection) }
end
