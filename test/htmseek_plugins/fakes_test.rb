# frozen_string_literal: true

require_relative "plugin_helper"

# The contracts, on the fakes and on what the core registers
Shelf = Htmseek::Shelf

module FilledShelf
  def setup
    Shelf.reset!
    Shelf.items["ferns"] = { title: "Ferns", text: "Ferns like shade.", room: "hall", year: 1998, keywords: %w[shade green], isbn: "978-1",
                             date: Date.new(2024, 5, 1), people: [ Htmseek::Person.new(name: "Ann Lee", places: [ "Oslo" ]) ] }
    Shelf.items["slugs"] = { title: "Slugs", text: "The slug eats the hosta.", links: [ Htmseek::Link.new(to: "ferns") ], details: { "pages" => 12 } }
  end

  def teardown = Shelf.reset!
end

class ShelfSourceTest < Minitest::Test
  include FilledShelf
  include Htmseek::Contracts::Source

  def source    = Shelf::Source.new(attached(where: "main"))
  def bad_where = "two words"
  def down!     = Shelf.down!
  def edit!     = Shelf.items["ferns"] = Shelf.items["ferns"].merge(text: "Ferns like rain.")
  def vanish!   = Shelf.items.delete("ferns")

  def test_it_takes_five_books_in_one_reading = assert_equal(5, Shelf::Source.about.limit(Htmseek::Settings.section("shelf")))

  def test_shelves_are_apart
    Shelf.items("attic")["maps"] = { title: "Maps", text: "Old maps." }

    assert_equal %w[maps], Shelf::Source.new(attached(where: "attic")).list.entries.map(&:key)
    refute_includes source.list.entries.map(&:key), "maps"
  end

  def test_a_listing_can_be_incomplete_and_the_shelf_come_up_again
    Shelf.complete = false
    Shelf.down!
    Shelf.up!

    refute source.list.complete
  end
end

class ShelfWateringTest < Minitest::Test
  include FilledShelf
  include Htmseek::Contracts::Enricher

  def enricher = Shelf::Watering.new({})

  def stored(id, key, **) = Htmseek::Stored.new(id:, kind: "shelf", key:, title: key, text: "About #{key}", **)

  def stored_list = [ stored(1, "ferns"), stored(2, "slugs"), stored(3, "moss", details: { "watered" => true }) ]

  def test_it_can_say_later
    Shelf.dry << "ferns"

    assert_equal :later, enricher.call(stored_list)[1]
    assert_kind_of Htmseek::Enrichment, enricher.call(stored_list)[2]
  end

  def test_what_was_watered_does_not_need_it
    assert_equal [ true, true, false ], stored_list.map { enricher.needs?(it) }
  end
end

class ShelfStickersTest < Minitest::Test
  include Htmseek::Contracts::Enricher

  def enricher    = Shelf::Stickers.new(Htmseek::Settings.section("shelf"))
  def stored_list = [ Htmseek::Stored.new(id: 1, kind: "shelf", key: "a", title: "A", text: "a") ]

  def test_it_reads_the_settings_of_its_plugin = assert_equal("title", enricher.settings["order"])

  def test_it_runs_wherever_the_extension_is_installed
    reasons = Htmseek.registry.enrichers_for(domain: "general", kinds: %w[shelf]).to_h

    assert_equal "the stickers extension is installed", reasons[Shelf::Stickers]
  end
end

class ShelfFacetsTest < Minitest::Test
  include FilledShelf
  include Htmseek::Contracts::Facets

  def facets = Shelf::FACETS

  def documents
    source = Shelf::Source.new(Htmseek::Attached.new(id: 1, name: "Main", where: "main"))
    source.list.entries.map { source.fetch(it) } + [ Htmseek::Document.new(title: "A", text: "a", facets: { "sticker" => true }) ]
  end
end

class CoreFacetsTest < Minitest::Test
  include Htmseek::Contracts::Facets

  def facets    = [ Htmseek::Core::SOURCE ]
  def documents = [ Htmseek::Document.new(title: "A", text: "a", facets: { "source_ids" => [ 3, 4 ] }), Htmseek::Document.new(title: "B", text: "b") ]

  def test_it_reads_the_ids_that_the_core_writes = assert_equal([ [ "3", "4" ] ], values(facets.first))
end

class ShelfViewsTest < Minitest::Test
  include Htmseek::Contracts::Views

  def views       = Shelf::VIEWS
  def assets      = PluginFixtures::FOLDER.join("shelf/public")
  def plugin_name = "shelf"
end

class ShelfSettingsTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = PluginFixtures::FOLDER.join("shelf/config/settings.yml")
end

class CoreSettingsTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = Htmseek::Core::SETTINGS
end

class MossThemeTest < Minitest::Test
  include Htmseek::Contracts::Theme

  def theme = Htmseek::Garden::MOSS
end

class DarkThemeTest < Minitest::Test
  include Htmseek::Contracts::Theme

  # What the style sheet calls differently. A step 2.7 that writes the sheet from the theme removes this test.
  RENAMED = { "article" => "document" }.freeze

  def theme = Htmseek::Core::DARK

  def test_it_has_the_values_the_application_uses
    sheet = Htmseek::Plugins::APP_ROOT.join("public/css/tokens.css").read.scan(/--([a-z0-9-]+): (#\h{6})/).to_h { |name, value| [ RENAMED.fetch(name, name), value ] }
    ramp  = Htmseek::Plugins::APP_ROOT.join("public/js/charts.js").read[/RAMP = \[(.*?)\]/, 1].scan(/#\h{6}/)

    assert_equal sheet, theme.colours.slice(*sheet.keys)
    assert_equal ramp, theme.colours.select { |name, _| name.start_with?("ramp") }.values
  end
end

class LightThemeTest < Minitest::Test
  include Htmseek::Contracts::Theme

  def theme = Htmseek::Core::LIGHT

  def test_all_its_text_can_be_read_on_a_panel_and_on_the_field
    faint = %w[ink ink-2 ink-3 link good warn bad].product(%w[field panel]).reject do |text, ground|
      Htmseek::Contrast.ratio(theme.tokens[text], theme.tokens[ground]) >= Htmseek::Theme::TEXT
    end

    assert_empty faint
  end
end
