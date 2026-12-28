require "test_helper"

# What tells a page that its answer is from before a plugin changed
class RegistryDigestTest < ActiveSupport::TestCase
  def registry(*facets)
    Htmseek::Registry.new.tap { |one| one.register("htmseek-one", title: "One") { it.facets(*facets) } }
  end

  def facet(**) = Htmseek::Facet.new(**{ key: "room", label: "Room", type: :text, ** })

  test "it is another one when something else can be counted by" do
    assert_equal registry(facet).digest, registry(facet).digest
    assert_equal 4, [ registry, registry(facet), registry(facet(narrow: true)), registry(facet, facet(key: "wall")) ].map(&:digest).uniq.size
  end
end
