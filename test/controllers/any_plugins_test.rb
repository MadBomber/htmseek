require "test_helper"

# Every page opens for who is signed in, whatever plugins are there: all of them,
# only those of the tests, or none (see lib/tasks/core.rake), and with no
# collection at all
class AnyPluginsTest < ActionDispatch::IntegrationTest
  SITE  = %w[/collections /collections/new /plugins /settings /settings/core /themes.css].freeze
  LATER = %w[/jobs].freeze # it comes with Phase 5, and says so
  PLACE = %w[ /sources /sources/new /export/graph.html /api/names /api/status /api/overview /api/drawing /api/documents/forgotten /api/observatory/charts /api/observatory/meaning
              /api/knowledge/meta /api/knowledge/relations /api/knowledge/leads /api/knowledge/graph /api/search/choices /api/ask/current /api/ask/runs
              /api/ask/pages /api/memory/caretakers /api/memory/proposals /api/memory/health /api/memory/closeness /api/memory/life /api/memory/notes ].unshift("").freeze

  setup { sign_in }
  teardown { settle }

  # The caretakers look in a thread of their own, with a connection of its own: it is
  # done before the tables are emptied, here and by the next test
  def settle
    Htmseek::Caretakers.offices.values.each { it.queue.finish }
    [ Htmseek::Dataset.shelves, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear)
  end

  # @return [Hash{String => Integer}] address => status, of those that do not answer as they should
  def failing(paths, prefix = "", status: 200) = paths.to_h { |path| [ "#{prefix}#{path}", get("#{prefix}#{path}") ] }.reject { |_, answered| answered == status }

  test "the pages that are the same for all collections" do
    assert_empty failing(SITE)
    assert_empty failing(LATER, status: 501)
  end

  test "every page of a filled collection, whose domain may be missing" do
    assert_empty failing(PLACE, "/c/#{fixture_collection.slug}")
  end

  test "every page of a new collection of each domain" do
    Htmseek.registry.domains.each do |domain|
      assert_empty failing(PLACE, "/c/#{make_collection(domain: domain.name).slug}")
    end
  end

  test "the settings of every section that is there" do
    assert_empty failing(Htmseek.registry.settings.map { "/settings/#{it.name}" })
  end

  test "without a collection there are the list, a form for the first one and the settings" do
    HTM.db.run("TRUNCATE htmseek_collections CASCADE")

    assert_empty failing(SITE)
    get root_path
    assert_redirected_to collections_path
    follow_redirect!
    assert_select "a[href='#{new_collection_path}']"
  end
end
