# frozen_string_literal: true

require_relative "plugin_helper"

class RegistryTest < Minitest::Test
  include PluginFixtures

  # The core, a source with all its trimmings, a domain and an extension
  def full
    @full ||= Htmseek::Core.register(Htmseek::Registry.new).tap do |registry|
      sea, waves, tides = domain("sea", vocabularies: [ Htmseek::Vocabulary.new(name: "winds", title: "Winds") ]), source_class("waves"), enricher_class("tides", needs_domain: "sea", kinds: %w[waves])
      divers = enricher_class("divers", needs_extension: "people")
      registry.register("htmseek-sea", title: "Sea", role: "Reads waves") { it.domain(sea) }
      registry.register("htmseek-waves", title: "Waves") do |plugin|
        plugin.source(waves).enricher(tides).enricher(divers).facets([ facet("height", :number) ]).vocabularies(Htmseek::Vocabulary.new(name: "tags", title: "Tags"))
        plugin.views([ view("waves.b", kinds: %w[waves]), view("waves.a"), view("waves.first", order: 1, domain: "sea"), view("waves.page", slot: :page) ])
      end
    end
  end

  def test_the_core_alone_has_a_domain_two_themes_a_source_and_its_settings
    core = Htmseek::Core.register(Htmseek::Registry.new).check!

    assert_equal %w[general], core.domains.map(&:name)
    assert_equal %w[light dark], core.themes.map(&:name)
    assert_equal %w[core memories], core.settings.map(&:name)
    assert_equal %w[memories], core.sources.map { it.about.kind }
  end

  def test_the_form_for_a_new_source_opens_with_one_of_a_plugin
    assert_equal %w[waves memories], full.sources.map { it.about.kind }
  end

  def test_the_global_registry_has_the_core_first_and_the_fakes
    assert_equal "core", Htmseek.registry.plugins.first.name
    assert_equal %w[garden shelf], Htmseek.registry.check!.plugins.map(&:name) & %w[garden shelf]
  end

  def test_a_key_of_two_plugins_is_the_facet_that_knows_the_values_as_it_was_declared
    knows = facet("writers", :list, means: ->(_collection, name) { [ name ] })
    list  = facet("writers", :list, narrow: true)
    [ [ list, knows ], [ knows, list ] ].each do |one, other|
      facets = registry("htmseek-a": ->(plugin) { plugin.facets one }, "htmseek-b": ->(plugin) { plugin.facets other }).facets_for(kinds: [])

      assert_equal [ knows ], facets
    end
  end

  def test_of_facets_that_know_nothing_the_first_is_taken
    ground = Htmseek::Registry::Ground.new(domain: nil, kinds: [], registry: nil)
    first  = facet("writers", :list)

    assert_equal first, ground.one_of([ first, first.with(label: "Others") ])
  end

  def test_things_are_found_by_name_or_not_at_all
    assert_equal "Waves", full.source("waves").about.title
    assert_equal "Sea", full.domain("sea").title
    assert_equal :dark, full.theme("dark").scheme
    assert_equal [ nil, nil, nil ], [ full.source("x"), full.domain("x"), full.theme("x") ]
  end

  def test_an_enricher_runs_where_its_needs_are_met_and_says_why
    full.enrichers_for(domain: "sea", kinds: %w[waves]) => [ [ enricher, reason ] ]

    assert_equal "tides", enricher.about.name
    assert_equal "this collection's domain is sea and it has a Waves source", reason
    assert_empty full.enrichers_for(domain: "general", kinds: %w[waves])
    assert_empty full.enrichers_for(domain: "sea", kinds: %w[shelf])
  end

  def test_an_enricher_waits_for_its_extension
    assert_empty full.enrichers_for(domain: "general", kinds: [])
    full.register("htmseek-people", title: "People") { it.extension("people", title: "People") }

    assert full.extension?("people")
    assert_equal [ "the people extension is installed" ], full.enrichers_for(domain: "general", kinds: []).map(&:last)
  end

  def test_an_enricher_is_handed_the_settings_of_its_plugin
    assert_equal "shelf", Htmseek.registry.settings_of(Htmseek::Shelf::Watering).name
    assert_equal "waves", full.settings_of(full.enrichers.first).name
    assert_nil registry(one: -> { it.enricher enricher_class("x") }).then { it.settings_of(it.enrichers.first) }
  end

  def test_of_several_sections_it_is_the_one_named_after_the_plugin
    files = %w[aaa one].map { "section: #{it}\ntitle: #{it}\ngroup: Core\nkeys: {}\n" }
    file_with(files.first) do |other|
      file_with(files.last) do |own|
        registry = registry(one: -> { it.settings(other).settings(own).enricher(enricher_class("x")) })

        assert_equal "one", registry.settings_of(registry.enrichers.first).name
      end
    end
  end

  def test_the_fake_enricher_runs_in_a_garden_only
    run = ->(domain) { Htmseek.registry.enrichers_for(domain:, kinds: %w[shelf]).map(&:first) }

    assert_includes run["garden"], Htmseek::Shelf::Watering
    refute_includes run["general"], Htmseek::Shelf::Watering
  end

  def test_facets_of_a_source_are_for_its_documents_and_the_core_s_for_all
    assert_equal %w[source height], full.facets_for(kinds: %w[waves]).map(&:key)
    assert_equal %w[source], full.facets_for(kinds: []).map(&:key)
  end

  def test_vocabularies_are_the_domain_s_and_the_sources_own
    assert_equal %w[winds tags], full.vocabularies_for(domain: "sea", kinds: %w[waves]).map(&:name)
    assert_equal %w[tags], full.vocabularies_for(domain: "not installed", kinds: %w[waves]).map(&:name)
    assert_empty full.vocabularies_for(domain: "general", kinds: [])
  end

  def test_views_of_a_slot_come_in_their_order
    assert_equal %w[waves.first waves.a waves.b], full.views(:drawer, domain: "sea", kinds: %w[waves]).map(&:id)
    assert_equal %w[waves.a], full.views(:drawer, domain: "general", kinds: []).map(&:id)
  end

  def test_every_source_has_settings_for_what_becomes_of_documents_and_for_what_a_reading_may_take
    waves = full.settings.find { it.name == "waves" }

    assert_equal %w[core memories waves], full.settings.map(&:name)
    assert_equal({ "when_changed" => "keep a version", "when_deleted" => "keep", "reading_minutes" => 60, "reading_megabytes" => 100, "relook_limit" => 500 }, waves.keys.to_h { [ it.key, it.default ] })
    assert waves.keys.all?(&:per_source)
    assert_empty waves.problems
  end

  def test_a_source_s_own_settings_come_before_those_of_the_core
    shelf = Htmseek.registry.settings.find { it.name == "shelf" }

    assert_equal %w[limit dusty order when_changed when_deleted reading_minutes reading_megabytes relook_limit], shelf.keys.map(&:key)
    assert_equal %w[replace forget], shelf.keys[3, 2].map(&:default)
  end
end

class RegisteredPluginTest < Minitest::Test
  def plugin(name) = Htmseek.registry.plugins.find { it.name == name }

  def test_a_plugin_says_what_it_does
    assert_equal({ "Fetches" => "shelves, catalogues", "Enriches" => "Watering, Stickers", "Facets" => "Room, Year, Keywords, Authors, ISBN, Has a sticker", "Shows" => "On the shelf", "Settings" => "Shelf, Catalogue" },
                 plugin("shelf").hooks)
    assert_equal({ "Reads as" => "Garden", "Looks" => "Moss", "Extends" => "Stickers", "Vocabularies" => "Beds" }, plugin("garden").hooks)
  end

  def test_a_plugin_goes_under_the_headings_of_what_it_brings
    assert_equal %w[Sources], plugin("shelf").groups
    assert_equal %w[Domains Themes Extensions], plugin("garden").groups
  end

  def test_a_plugin_is_frozen_and_not_changed_afterwards
    assert plugin("shelf").frozen?
    assert plugin("shelf").views.frozen?
  end
end

class RegistrationTest < Minitest::Test
  include PluginFixtures

  def test_a_class_that_is_no_source_is_refused_with_what_it_lacks
    error = assert_raises(Htmseek::PluginError) { Htmseek::Registration.new.source(Class.new { def list = nil }) }

    assert_match(/lacks: < Htmseek::Source, \.check, #fetch, \.about giving a Htmseek::SourceInfo\z/, error.message)
  end

  def test_a_class_that_is_no_enricher_is_refused
    assert_raises(Htmseek::PluginError) { Htmseek::Registration.new.enricher(source_class("x")) }
  end

  def test_a_class_whose_about_is_something_else_is_refused
    silent = Class.new(source_class("x")) { def self.about = "x" }

    assert_match(/lacks: \.about giving a Htmseek::SourceInfo/, assert_raises(Htmseek::PluginError) { Htmseek::Registration.new.source(silent) }.message)
  end

  def test_tables_assets_and_engines_are_kept
    given = Htmseek::Registration.new.tables(prefix: "authors", migrations: "db").assets("public").engine(String).given

    assert_equal Htmseek::Tables.new(prefix: "authors", migrations: Pathname("db")), given[:tables].first
    assert_equal [ [ Pathname("public") ], [ String ] ], given.values_at(:assets, :engines)
  end
end

class RegistryCheckTest < Minitest::Test
  include PluginFixtures

  def assert_both_named(message, *words) = [ "one", "two", *words ].each { assert_includes message, it }

  def test_a_source_kind_twice
    assert_both_named refusal(one: -> { it.source source_class("waves") }, two: -> { it.source source_class("waves") }), "source kind", "waves"
  end

  def test_a_domain_a_theme_or_an_enricher_twice
    assert_both_named refusal(one: -> { it.domain domain }, two: -> { it.domain domain }), 'domain "sea"'
    assert_both_named refusal(one: -> { it.theme Htmseek::Core::DARK }, two: -> { it.theme Htmseek::Core::DARK }), 'theme "dark"'
    assert_both_named refusal(one: -> { it.enricher enricher_class("x") }, two: -> { it.enricher enricher_class("x") }), 'enricher "x"'
  end

  def test_a_view_or_a_settings_section_twice
    assert_both_named refusal(one: -> { it.views [ view("a.b") ] }, two: -> { it.views view("a.b") }), 'view "a.b"'
    assert_both_named refusal(one: -> { it.settings Htmseek::Core::SETTINGS }, two: -> { it.settings Htmseek::Core::SETTINGS }), 'section "core"'
  end

  def test_a_section_with_the_name_of_another_plugin_s_source
    %w[when_changed when_deleted reading_minutes reading_megabytes].each do |key|
      file_with("section: waves\ntitle: W\ngroup: Sources\nkeys: { #{key}: { type: boolean, default: true } }\n") do |file|
        assert_match(/"#{key}" of waves is added by the core \(one\)/, refusal(one: -> { it.source(source_class("waves")).settings(file) }))
      end
    end
  end

  def test_one_facet_with_two_types
    assert_both_named refusal(one: -> { it.facets facet("year", :number) }, two: -> { it.facets facet("year") }), "year", "number in one", "text in two"
    registry(one: -> { it.facets facet("year") }, two: -> { it.facets facet("year", label: "Jahr") }).check!
  end

  def test_one_vocabulary_with_two_meanings
    plants = ->(title) { -> { it.vocabularies Htmseek::Vocabulary.new(name: "plants", title:, item: "plant") } }

    torn   = registry(one: plants["Plants"], two: plants["Herbs"]).check!

    assert_both_named torn.warnings.sole, 'vocabulary "plants"'
    assert_empty registry(one: plants["Plants"], two: plants["Plants"]).check!.warnings
  end

  # Of a source, or of a domain
  def test_an_open_vocabulary_without_a_prefix
    open = Htmseek::Vocabulary.new(name: "tags", title: "Tags", open: true)

    [ -> { it.vocabularies open }, -> { it.domain domain(vocabularies: [ open ]) }, -> { it.vocabularies(open).domain(domain(vocabularies: [ open ])) } ].each do |plugin|
      assert_equal 'The vocabulary "tags": is open, but has no prefix of lower case letters, digits and - (one)', refusal(one: plugin)
    end
    registry(one: -> { it.vocabularies open.with(prefix: "tags") }).check!
  end

  def test_an_open_vocabulary_whose_prefix_is_another_s
    named = ->(name, prefix, open = true) { -> { it.vocabularies Htmseek::Vocabulary.new(name:, title: name, prefix:, open:) } }

    [ %w[files files], %w[files files:x], %w[files:x files] ].each { |mine, theirs| assert_both_named refusal(one: named["a", mine], two: named["b", theirs]), mine, theirs, "overlaps" }
    assert_both_named refusal(one: named["a", "files"], two: named["b", "files:x", false]), "overlaps"
    registry(one: named["a", "files"], two: named["b", "filesystem"]).check!
    registry(one: named["a", "files", false], two: named["b", "files:x", false]).check!

    assert_both_named refusal(one: named["a", "files"], two: named["a", "folders"]), '"a"', "differ"
    assert_both_named refusal(one: named["a", "files"], two: named["a", "files", false]), '"a"', "differ"
    registry(one: named["a", "files"], two: named["a", "files"]).check!
    assert_match(/longer than 60 characters/, refusal(one: named["a", "f" * 61]))
  end

  def test_a_source_with_a_shortest_interval_or_a_format_that_is_not_possible
    source = source_class("waves", shortest: 0, format: :html)

    assert_equal 2, refusal(one: -> { it.source source }).lines.grep(/shortest must be|format must be/).size
  end

  def test_a_facet_the_core_writes
    assert_match(/"piece" is reserved for the core \(one\)/, refusal(one: -> { it.facets facet("piece", :number) }))
  end

  def test_a_place_outside_the_palette_or_used_twice
    assert_match(/"sea": gives kind1 the place 9.*\(one\)/, refusal(one: -> { it.domain domain(places: [ 1, 9 ]) }))
    assert_match(/gives place 2 to kind0 and kind2/, refusal(one: -> { it.domain domain(places: [ 2, 1, 2 ]) }))
    registry(one: -> { it.domain domain(places: [ nil, nil, 8 ]) }).check!
  end

  def test_table_prefixes_that_overlap
    tables = ->(prefix) { -> { it.tables(prefix:, migrations: "db") } }

    assert_both_named refusal(one: tables["authors"], two: tables["authors_old"]), "authors_old", "overlap"
    assert_both_named refusal(one: tables["authors"], two: tables["authors_"]), "overlap"
    registry(one: tables["authors"], two: tables["authorship"]).check!
  end

  def test_a_table_prefix_of_the_core
    tables = ->(prefix) { -> { it.tables(prefix:, migrations: "db") } }

    %w[htmseek htmseek_ htmseek_old htmseeker].each { |prefix| assert_match(/begins with htmseek, which is reserved.*\(one\)/, refusal(one: tables[prefix]), prefix) }
    assert_match(/not lower case/, refusal(one: tables["Au thors"]))
    registry(core: tables["htmseek"], one: tables["authors"]).check!
  end

  def test_a_source_or_an_enricher_that_says_something_impossible
    source = source_class("Bad Kind")
    late   = enricher_class("late", batch: 0)

    assert_match(/The source "Bad Kind": kind must be lower case.*\(one\)/, refusal(one: -> { it.source source }))
    assert_match(/The enricher "late": batch must be 1 or more \(one\)/, refusal(one: -> { it.enricher late }))
  end

  def test_a_policy_that_does_not_exist
    source = source_class("waves", when_changed: "burn", when_deleted: "burn")

    assert_equal 2, refusal(one: -> { it.source source }).scan(/when_\w+ must be one of/).size
  end

  def test_a_limit_that_is_no_number_of_its_settings
    waves = source_class("waves", limit_setting: "limit")
    file_with("section: waves\ntitle: W\ngroup: Sources\nkeys: { limit: { type: string, default: a } }\n") do |text|
      [ -> { it.source waves }, -> { it.source(waves).settings(text) } ].each do |plugin|
        assert_match(/The source "waves": limit_setting "limit" is no integer among its settings \(one\)/, refusal(one: plugin))
      end
    end
  end

  def test_a_facet_or_a_view_of_an_unknown_sort
    assert_match(/"x" has the unknown type :colour \(one\)/, refusal(one: -> { it.facets facet("x", :colour) }))
    assert_match(/"a.b" has the unknown slot :attic \(one\)/, refusal(one: -> { it.views view("a.b", slot: :attic) }))
  end

  def test_a_theme_that_cannot_be_used
    theme = Htmseek::Core::DARK.with(name: "x\"] {", tokens: Htmseek::Core::DARK.tokens.merge("ink" => "red"))

    assert_match(/The theme "x\\"\] \{": name must be.*\(one\)/, refusal(one: -> { it.theme theme }))
    assert_match(/ink is "red", not a colour.*\(one\)/, refusal(one: -> { it.theme theme }))
  end

  def test_a_domain_with_a_question_or_a_cue_that_cannot_be_used
    question = Htmseek::QuestionForm.new(pattern: /what/, asks: "a", answers: "b", text: "What %s?")
    cue      = Htmseek::Cue.new(predicate: "eats", pattern: /eats/, direction: :up)

    assert_match(/The domain "sea": the question "What %s\?" has no named capture/, refusal(one: -> { it.domain domain(questions: [ question ]) }))
    assert_match(/The domain "sea": the cue "eats" must be forward or reverse/, refusal(one: -> { it.domain domain(relations: Htmseek::Relations.new(cues: [ cue ])) }))
  end

  def test_a_setting_the_core_adds
    file_with("section: waves\ntitle: W\ngroup: Sources\nkeys: { when_changed: { type: boolean, default: true } }\n") do |file|
      assert_match(/"when_changed" of waves is added by the core \(one\)/, refusal(one: -> { it.source(source_class("waves")).settings(file) }))
    end
  end

  def test_a_plugin_that_serves_files_outside_its_own_name_is_refused
    Dir.mktmpdir do |base|
      %w[plugins/one/a.js js/ui.js plugins/two/b.js].each { |file| Pathname(base).join(file).tap { it.dirname.mkpath }.write("") }

      assert_equal "It serves /js/ui.js, /plugins/two/b.js: a plugin's files belong below /plugins/one/ (htmseek-one)", refusal("htmseek-one": -> { it.assets base })
      assert_equal %w[a b c d].map { "#{it}.js" }, Dir.mktmpdir { |many| %w[a b c d].each { |name| File.write(File.join(many, "#{name}.js"), "") } && Htmseek::Registry::Plugin.astray([ Pathname(many) ], "one") }
    end
  end

  def test_everything_wrong_is_said_at_once
    assert_equal 2, refusal(one: -> { it.domain(domain).facets(facet("kind")) }, two: -> { it.domain domain }).lines.size
  end

  def test_a_need_for_something_not_installed_is_no_error
    assert registry(one: -> { it.enricher enricher_class("x", needs_domain: "nowhere", needs_extension: "nothing") }).check!
  end

  def test_a_plugin_says_which_plugins_it_needs_by_the_name_they_register_under
    registry = registry("htmseek-one": -> { it.needs("two").needs("htmseek-three", :two) }, "htmseek-two": proc { }, "htmseek-three": proc { })

    assert_equal [ %w[two three], [], [] ], registry.plugins.map(&:needs)
    assert_equal "htmseek-two", registry.plugin("two").gem
    assert_nil registry.plugin("four")
    assert registry.check!
  end

  def test_a_plugin_whose_needed_plugin_is_not_installed_is_refused_with_both_names_and_what_to_install
    said = refusal("htmseek-one": -> { it.needs "two", "three" }, "htmseek-three": proc { })

    assert_equal "htmseek-one needs the plugin two, which is not installed. Install htmseek-two (docs/managing/plugins.md says how), or take htmseek-one out.", said
  end

  def test_a_needed_plugin_may_be_registered_after_the_one_that_needs_it
    needy = -> { it.needs "late" }

    assert registry("htmseek-early": needy, "htmseek-late": proc { }).check!
    assert registry("htmseek-late": proc { }, "htmseek-early": needy).check!
  end

  def test_plugins_that_need_each_other_are_refused_once_for_each_circle
    said = refusal("htmseek-a": -> { it.needs "b" }, "htmseek-b": -> { it.needs "c" }, "htmseek-c": -> { it.needs "a" },
                   "htmseek-d": -> { it.needs "a" }, "htmseek-e": -> { it.needs "f" }, "htmseek-f": -> { it.needs "e" })

    assert_equal [ "htmseek-a and htmseek-b and htmseek-c need each other, in a circle. Take a need out of one of them: what they share can be a plugin of its own.",
                   "htmseek-e and htmseek-f need each other, in a circle. Take a need out of one of them: what they share can be a plugin of its own." ], said.lines(chomp: true)
  end

  def test_a_plugin_that_needs_itself_is_refused
    assert_equal "htmseek-a says that it needs itself. Take that need out.", refusal("htmseek-a": -> { it.needs "a" })
  end

  def test_two_ways_to_the_same_plugin_are_no_circle
    assert registry("htmseek-a": -> { it.needs "b", "c" }, "htmseek-b": -> { it.needs "d" }, "htmseek-c": -> { it.needs "d" }, "htmseek-d": proc { }).check!
  end

  def test_all_that_a_plugin_needs_is_what_its_needed_plugins_need_too_each_once
    registry = registry("htmseek-a": -> { it.needs "b", "c" }, "htmseek-b": -> { it.needs "c" }, "htmseek-c": -> { it.needs "d", "a" }, "htmseek-d": proc { })

    assert_equal %w[b c d], registry.needs_of("a")
    assert_equal %w[d a b], registry.needs_of("c")
    assert_empty registry.needs_of("d")
    assert_empty registry.needs_of("nobody")
  end
end
