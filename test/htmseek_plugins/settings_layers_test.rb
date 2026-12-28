# frozen_string_literal: true

require_relative "plugin_helper"

# A store that keeps saved values in memory
class HashStore
  def initialize = @rows = {}

  def rows(section) = @rows.fetch(section, {})

  def write(section, key, value, by:)
    (@rows[section] ||= {})[key] = Htmseek::Settings::Store::Saved.new(value:, by:, at: Time.now)
  end

  def delete(section, key) = @rows[section]&.delete(key)

  def transaction = yield
end

# A source as far as the settings care
OwnValues = Struct.new(:kind, :overrides)

module SettingsLayersHelp
  include PluginFixtures

  Settings = Htmseek::Settings
  WHO      = "me@example.org"
  FILE     = <<~YAML
    section: a
    title: A
    group: Core
    keys:
      number: { type: integer, default: 1, min: 1, max: 100, per_source: true, env: A_NUMBER, help: h }
      plain: { type: integer, default: 1, env: A_PLAIN, help: h }
      flag: { type: boolean, default: true, per_source: true, help: h }
      name: { type: string, default: x, help: h }
      at: { type: time, default: "04:00", help: h }
      which: { type: choice, choices: [p, q], default: p, per_source: true, help: h }
  YAML

  def with_section
    file_with(FILE) do |file|
      @registry = registry(one: -> { it.settings file })
      @store    = HashStore.new
      yield
    end
  end

  def read(key, env: {}, **) = Settings.get("a", key, registry: @registry, store: @store, env:, **)

  def save(key, value) = Settings.set("a", key, value, by: WHO, registry: @registry, store: @store)

  def section = Settings.find("a", @registry)

  def own(**values) = OwnValues.new("a", values.transform_keys(&:to_s))
end

class SettingsPrecedenceTest < Minitest::Test
  include SettingsLayersHelp

  def test_the_first_of_four_wins
    with_section do
      env = { "A_NUMBER" => "3" }
      source = own(number: 4)
      assert_equal [ 1, 3 ], [ read("number"), read("number", env:) ]
      save("number", "2")
      assert_equal [ 2, 2, 4 ], [ read("number"), read("number", env:), read("number", env:, source:) ]
      Settings.reset("a", "number", registry: @registry, store: @store)
      assert_equal 3, read("number", env:)
    end
  end

  def test_every_type_is_saved_typed_and_read_back
    with_section do
      { "number" => [ "7", 7 ], "flag" => [ "false", false ], "name" => [ "", "" ], "at" => [ "23:05", "23:05" ], "which" => [ "q", "q" ] }.each do |key, (given, typed)|
        assert_equal typed, save(key, given)
        assert_equal typed, read(key)
      end
      assert_equal({ "number" => 7, "plain" => 1, "flag" => false, "name" => "", "at" => "23:05", "which" => "q" },
                   Settings.section("a", registry: @registry, store: @store, env: {}))
    end
  end

  def test_only_a_setting_for_each_source_takes_a_source_s_own
    with_section do
      source = own(number: "9", plain: 9, flag: false, which: "q")
      assert_equal [ 9, 1, false, "q" ], %w[number plain flag which].map { read(it, source:) }
    end
  end

  def test_the_own_values_of_a_source_of_another_kind_are_not_these
    with_section do
      assert_equal 1, read("number", source: OwnValues.new("b", { "number" => 9 }))
      assert_equal 1, read("number", source: nil)
    end
  end

  def test_what_no_longer_fits_is_passed_over
    with_section do
      @store.write("a", "number", 500, by: WHO)

      assert_equal 1, read("number")
      assert_equal 1, read("number", source: own(number: "many"))
    end
  end

  def test_an_impossible_environment_counts_only_when_it_is_its_turn
    with_section do
      env = { "A_NUMBER" => "many" }
      assert_raises(Settings::Invalid) { read("number", env:) }
      save("number", 2)
      assert_equal 2, read("number", env:)
    end
  end
end

class SettingsPageValuesTest < Minitest::Test
  include SettingsLayersHelp

  def layers(env: {}) = Settings::Layers.for("a", source: nil, store: @store, env:)

  def row(key, **) = Settings::Row.of(section.setting(key), layers(**))

  def test_a_row_says_where_its_value_is_from
    with_section do
      assert_equal [ 1, :default, nil, nil ], row("number").then { [ it.value, it.origin, it.saved, it.problem ] }
      assert_equal [ 3, :environment ], row("number", env: { "A_NUMBER" => "3" }).then { [ it.value, it.origin ] }
      save("number", 2)
      assert_equal [ 2, :saved, WHO ], row("number").then { [ it.value, it.origin, it.saved.by ] }
    end
  end

  def test_a_row_knows_what_its_field_shows
    with_section do
      assert_equal "1", row("number").shown
      assert_equal "", row("plain", env: { "A_PLAIN" => "x" }).shown
    end
  end

  def test_a_row_says_what_is_wrong
    with_section do
      assert_match(/A_PLAIN is not usable: plain must be a whole number/, row("plain", env: { "A_PLAIN" => "x" }).problem)
      @store.write("a", "number", 500, by: WHO)
      assert_match(/saved value 500 is not used: number must be 100 or less/, row("number").problem)
      assert_equal [ "typed", "why", "500" ], row("number").typed("typed", "why", "500").then { [ it.value, it.problem, it.shown ] }
    end
  end

  def read_form(given, **) = Settings::Submission.read(section, given, layers(**))

  def test_a_submission_keeps_only_what_differs
    with_section do
      save("number", 2)
      given = { "number" => "2", "plain" => "1", "flag" => "false", "name" => "y", "at" => "04:00", "other" => "1" }

      assert_equal({ "flag" => false, "name" => "y" }, read_form(given).changes)
      assert_empty read_form(given).problems
    end
  end

  def test_only_what_the_person_changed_is_written
    with_section do
      shown = { "number" => "1", "plain" => "1", "name" => "x" }
      save("number", 80) # somebody else, after the page was shown
      sent = Settings::Submission.read(section, shown.merge("name" => "y"), layers, was: shown)

      assert_equal({ "name" => "y" }, sent.changes)
    end
  end

  def test_a_field_left_as_it_was_shown_is_not_read
    with_section do
      sent = Settings::Submission.read(section, { "flag" => "", "which" => "" }, layers, was: { "flag" => "", "which" => "" })

      assert_equal [ {}, {} ], [ sent.changes, sent.problems ]
    end
  end

  def test_all_are_looked_at_before_any_is_written
    with_section do
      assert_raises(Settings::Invalid) { Settings.set_all("a", { "number" => 3, "which" => "z" }, by: WHO, registry: @registry, store: @store) }
      assert_equal 1, read("number")
    end
  end

  def test_a_submission_is_summed_up_and_saved
    with_section do
      sent = read_form({ "number" => "3", "name" => "y" })
      Settings.set_all("a", sent.changes, by: WHO, registry: @registry, store: @store)

      assert_equal [ 3, "y" ], [ read("number"), read("name") ]
      assert_equal "Saved: number, name.", sent.summary
      assert_equal "Nothing was changed.", read_form({}).summary
    end
  end

  def test_a_submission_says_what_cannot_be_and_takes_what_mends_the_environment
    with_section do
      sent = read_form({ "number" => "0", "which" => "z", "plain" => "1" }, env: { "A_PLAIN" => "x" })

      assert_equal({ "number" => "number must be 1 or more", "which" => "which must be one of p, q" }, sent.problems)
      assert_equal({ "plain" => 1 }, sent.changes)
    end
  end

  def test_what_a_source_s_form_gives_goes_into_its_own_values
    with_section do
      current = { "number" => 5, "which" => "q", "gone" => 1 }
      merged  = Settings::Overrides.merge(section, current, { "number" => "", "flag" => "false", "which" => "z", "plain" => "9", "new" => "1" })

      assert_equal({ "which" => "z", "flag" => false, "gone" => 1 }, merged)
      assert_equal 5, current["number"]
    end
  end

  def test_what_a_source_cannot_have_of_its_own
    with_section do
      assert_empty Settings::Overrides.problems(section, { "number" => 5, "gone" => "x" })
      assert_equal [ "number must be 100 or less" ], Settings::Overrides.problems(section, { "number" => 500, "plain" => 2 })
      assert_equal({ "number" => 500 }, Settings::Overrides.kept(section, { "number" => 500, "plain" => 2, "gone" => 1 }))
    end
  end
end

# The shelf brings a section of its own, and the core its two settings of every source
class ShelfSettingsTest < Minitest::Test
  Settings = Htmseek::Settings

  def test_a_shelf_of_its_own_policy
    store = HashStore.new
    source = OwnValues.new("shelf", { "when_changed" => "keep a version", "limit" => 9 })

    assert_equal %w[replace forget], %w[when_changed when_deleted].map { Settings.get("shelf", it, store:) }
    Settings.set("shelf", "when_deleted", "keep", by: "me@example.org", store:)
    assert_equal [ "keep a version", "keep", 9 ], %w[when_changed when_deleted limit].map { Settings.get("shelf", it, source:, store:) }
  end
end
