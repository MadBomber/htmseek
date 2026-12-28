require "test_helper"

class InstalledFactsTest < ActiveSupport::TestCase
  def about(**) = Htmseek::EnricherInfo.new(name: "a", title: "Names", description: "d", **)

  test "an enricher with what it needs" do
    assert_equal "“Names”", Installed::Facts.enricher(about)
    assert_equal "“Names”, which needs the biology domain", Installed::Facts.enricher(about(needs_domain: "biology"))
    assert_equal "“Names”, which needs the a domain and the b extension", Installed::Facts.enricher(about(needs_domain: "a", needs_extension: "b"))
  end

  test "what there is nothing to say of is left out" do
    assert_equal({ "a" => "x" }, Installed::Facts.said({ "a" => "x", "b" => "" }))
  end

  test "a domain without a vocabulary says so" do
    assert_match(/\ANone:/, Installed::Facts.domain(Htmseek::Core::GENERAL)["Vocabulary"])
  end
end
