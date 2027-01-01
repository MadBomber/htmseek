require "test_helper"
require "support/shelves"

class InstalledTest < ActiveSupport::TestCase
  def use(times, collections = times, names = []) = Installed::Usage::Use.new(times:, collections:, names:)

  # The core and the two fakes
  def registry
    Htmseek::Registry.new.tap do |made|
      Htmseek::Core.register(made)
      fakes = Htmseek.registry.plugins.select { %w[htmseek-shelf htmseek-garden].include?(it.gem) }
      made.plugins.concat(fakes)
    end
  end

  def installed(sources: {}, domains: {}, of: registry, idle: {}) = Installed.new(registry: of, usage: Installed::Usage.new(sources:, domains:), idle:)

  def cards(...) = installed(...).groups.values.flatten

  test "every source, domain, theme, enricher and extension once, under its heading" do
    groups = installed.groups

    assert_equal [ "Sources", "Domains", "Themes", "Extensions", "Also installed" ], groups.keys
    assert_equal [ "Memories of HTM", "Shelf", "Catalogue" ], groups["Sources"].map(&:title)
    assert_equal [ "General", "Garden" ], groups["Domains"].map(&:title)
    assert_equal registry.themes.map(&:title).sort, groups["Themes"].flat_map { it.facts["Themes"].split(", ").map { |one| one[/\A(.*) \(/, 1] } }.sort
    assert_equal [ "Stickers" ], groups["Extensions"].map(&:title)
  end

  test "everything that a plugin brings is told once" do
    said = cards.flat_map { it.facts.values }.join("\n")
    plugins = registry.plugins

    plugins.flat_map(&:enrichers).each { assert_equal 1, said.scan("“#{it.about.title}”").size, it.about.title }
    facets = cards.flat_map { it.facts.fetch("Facets", "").split(/[,;] /) }
    assert_equal plugins.flat_map(&:facets).map(&:label).sort, facets.sort
    plugins.flat_map(&:views).each { assert_equal 1, said.scan(it.title).size, it.title }
    plugins.flat_map(&:tables).each { assert_equal 1, said.scan("#{it.prefix}_*").size }
    assert_equal plugins.flat_map(&:settings).map(&:name).sort, cards.flat_map(&:sections).map(&:name).sort
  end

  test "where each is used" do
    used = installed(sources: { "shelf" => use(3, 1) }, domains: { "garden" => use(2), "general" => use(1) }).groups

    assert_equal "attached 3 times in 1 collection", used["Sources"].find { it.title == "Shelf" }.use
    assert_equal [ "picked by 1 collection", "picked by 2 collections" ], used["Domains"].map(&:use)
    assert_equal [ "in every collection" ], used["Extensions"].map(&:use)
    assert_equal [ "in the theme switch" ], used["Themes"].map(&:use).uniq
    unused = installed.groups
    assert_equal [ "not attached yet", "not picked yet" ], [ unused["Sources"].first.use, unused["Domains"].first.use ]
  end

  test "what a plugin is gone for is named with those that use it" do
    used = installed(sources: { "waves" => use(2, 1, %w[Buoys Tides]) }, domains: { "sea" => use(1, 1, %w[Coast]), "general" => use(1) })

    assert_equal [ [ :source, "waves", %w[Buoys Tides] ], [ :domain, "sea", %w[Coast] ] ], used.missing.map { it.to_h.values }
  end

  test "what is gone is said, with what that means" do
    missing = ->(what, users) { Installed::Missing.new(what:, name: "sea", users:).sentence }
    assert_equal "The plugin of sea sources is not installed: Buoys is not read.", missing.call(:source, %w[Buoys])
    assert_equal "The plugin of the domain sea is not installed: A and B are read as General.", missing.call(:domain, %w[A B])
  end

  test "the plugins that are in the bundle and were not loaded, each with the reason" do
    assert_empty installed.idle
    assert_equal [ "htmseek-web is not loaded." ], installed(idle: { "web" => "htmseek-web is not loaded." }).idle
  end

  test "with only the core there is the source of memories and no extension" do
    core = Htmseek::Registry.new.tap { Htmseek::Core.register(it) }
    groups = installed(of: core).groups

    assert_equal [ "Memories of HTM" ], groups["Sources"].map(&:title)
    assert_empty groups["Extensions"]
    assert_equal [ "General" ], groups["Domains"].map(&:title)
    assert_equal [ "HTMseek" ], groups["Also installed"].map(&:title)
    assert_equal [ "core" ], groups["Also installed"].first.sections.map(&:name)
  end

  test "an enricher that a plugin brings alone is also installed" do
    alone = Htmseek::Registry.new
    alone.register("htmseek-watering", title: "Watering") { it.enricher Htmseek::Shelf::Watering }
    card = cards(of: alone).sole

    assert_equal [ "Watering", "plugin" ], [ card.title, card.role ]
    assert_match Htmseek::Shelf::Watering.about.title, card.facts["Enrichers"]
  end

  test "what a plugin needs is told once, where the rest of it is told" do
    made = Htmseek::Registry.new
    made.register("htmseek-shelves", title: "Shelves") { it.needs("garden", "ward").source(Htmseek::Shelf::Source).source(Htmseek::Shelf::Catalogue) }
    made.register("htmseek-bare", title: "Bare") { it.needs "shelves" }

    assert_equal [ "htmseek-garden, htmseek-ward", nil, "htmseek-shelves" ], cards(of: made).map { it.facts["Needs"] }
    assert_equal [ "Bare", "plugin" ], cards(of: made).last.then { [ it.title, it.role ] }
    assert cards.none? { it.facts.key?("Needs") }, "no fake needs another"
  end

  test "the two counts are one query each, with the names" do
    garden = make_collection("Beds", domain: "garden")
    other  = make_collection("Sleep")
    [ garden, other ].each { |collection| Source.create(collection_id: collection.id, kind: "shelf", name: "Shelf of #{collection.name}", where: "main", every_hours: 24) }
    usage = Installed::Usage.new

    assert_equal [ 2, 2, [ "Shelf of Beds", "Shelf of Sleep" ] ], usage.sources.fetch("shelf").to_h.values
    assert_equal [ 1, [ "Beds" ] ], usage.domains.fetch("garden").to_h.values_at(:times, :names)
  end
end
