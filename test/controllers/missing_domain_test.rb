require "test_helper"
require_relative "../support/gone_plugins"

# A collection whose plugin is not installed any more, its profile included
class MissingDomainTest < ActionDispatch::IntegrationTest
  include GonePlugins

  setup do
    @place    = make_collection("Garden", domain: "garden")
    source    = Source.create(collection_id: @place.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24)
    @document = remember_document("one", collection: @place, source:, kind: "shelf", title: "Notes", text: "Slugs eat hostas.")
    @path     = HTM.config.domain.path
    @place.within { HTM::EnrichmentStamp.mark(@document.node_id, :entities) }
    forget
  end

  teardown do
    HTM.config.domain.path = @path
    forget
  end

  def forget = [ Htmseek::Dataset.shelves, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear)

  def types  = @place.within { HTM::Domain.active.type_names }
  def stamps = HTM.db[:nodes].where(namespace: @place.namespace).order(:id).select_map(:metadata)

  test "HTM itself cannot read it" do
    without("garden") { assert_raises(HTM::DomainError) { HTM.with_namespace(@place.namespace) { HTM::Domain.active } } }
  end

  test "every page that asks HTM answers, and as for a general one" do
    sign_in
    without("garden") do
      %w[knowledge/meta knowledge/matrix overview drawing memory/health memory/caretakers].each do |path|
        get at("/api/#{path}", @place)
        assert_response :success, path
      end
      Htmseek::Caretakers.for(@place).queue.finish # else its thread outlives the test
      assert_empty Htmseek::Caretakers.for(@place).queue.status.values.map { it[:error] }.compact
      get at("/api/knowledge/meta", @place)
      assert_includes JSON.parse(response.body)["predicates"].map { it["name"] }, "works_for"
      assert_equal "general", Htmseek::Dataset.for(@place.refresh).domain.name
    end
  end

  test "an import asks for the kinds of a general one, in the answers' namespace too" do
    without("garden") do
      assert_equal %w[person organization location product event], types
      assert_equal types, @place.answers { HTM.config.entity_types }
      assert_kind_of HTM, @place.memory("Atlas Reader")
      assert_nothing_raised { @place.within { HTM::EnrichmentStamp.domain_details(:entities) } }
    end
  end

  test "nothing is assigned or counted as read otherwise, and the plugin's return is the end of it" do
    before = stamps
    without("garden") do
      types
      assert_equal %w[garden], HTM::Domain.assigned[@place.namespace]
      assert_equal [ 0, 0 ], @place.within { HTM::Domain.drift(@place.namespace) }.then { [ it.tags, it.entities ] }
      assert_equal before, stamps
    end
    assert_equal %w[plant pest soil], types
  end

  test "the page of the collections says what is missing" do
    without("garden") do
      get collections_path
      assert_select "#collection_#{@place.id} td.bad", "General. The plugin of its domain, garden, is missing"
    end
  end

  test "two that are gone are both read" do
    ward = make_collection("Ward", domain: "ward")
    without("garden", "ward") do
      types
      ward.within { HTM::Domain.active }
      assert_includes types, "person"
    end
  end
end
