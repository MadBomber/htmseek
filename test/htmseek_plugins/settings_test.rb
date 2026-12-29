# frozen_string_literal: true

require_relative "plugin_helper"

class SettingTest < Minitest::Test
  include PluginFixtures

  Invalid = Htmseek::Settings::Invalid

  def setting(type, default, **) = Htmseek::Setting.new(key: "it", type:, default:, **)

  def refused(setting, value) = assert_raises(Invalid) { setting.cast(value) }.message

  def test_each_type_reads_what_a_form_sends
    assert_equal 12, setting("integer", 1).cast("12")
    assert_equal [ true, false, true, false ], [ "true", "0", true, false ].map { setting("boolean", true).cast(it) }
    assert_equal "", setting("string", "x").cast("")
    assert_equal "23:59", setting("time", "04:00").cast("23:59")
    assert_equal "b", setting("choice", "a", choices: %w[a b]).cast("b")
  end

  def test_each_type_refuses_in_words
    assert_equal "it must be a whole number", refused(setting("integer", 1), "1.5")
    assert_equal "it must be true or false", refused(setting("boolean", true), "maybe")
    assert_equal "it must be text", refused(setting("string", ""), 3)
    assert_equal 'it must be a time such as "04:00"', refused(setting("time", "04:00"), "24:00")
    assert_equal "it must be one of a, b", refused(setting("choice", "a", choices: %w[a b]), "c")
  end

  def test_limits
    limited = setting("integer", 5, min: 1, max: 9)

    assert_equal [ 1, 9 ], [ limited.cast(1), limited.cast(9) ]
    assert_equal "it must be 1 or more", refused(limited, 0)
    assert_equal "it must be 9 or less", refused(limited, 10)
  end

  def test_the_environment_comes_before_the_default
    named = setting("integer", 5, env: "IT", max: 9)

    assert_equal [ 7, 5, 5 ], [ { "IT" => "7" }, { "IT" => "" }, {} ].map { named.value_in(it) }
    assert_raises(Invalid) { named.value_in({ "IT" => "10" }) }
    assert_equal 5, setting("integer", 5).value_in({ "IT" => "7" })
  end

  def test_a_setting_is_in_use_unless_it_says_not
    assert_equal [ true, false ], [ setting("integer", 1), setting("integer", 1, wired: false) ].map(&:wired)
    assert_equal [ "it has a wired that is neither true nor false" ], setting("integer", 1, wired: "no").problems
  end

  def test_a_setting_may_have_a_title
    assert_equal [ nil, "Pages at most" ], [ setting("integer", 1), setting("integer", 1, title: "Pages at most") ].map(&:title)
    [ "", " ", 5 ].each { assert_equal [ "it has a title that is no text" ], setting("integer", 1, title: it).problems, it.inspect }
    file_with("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: integer, default: 1, title: Most } }\n") { assert_equal "Most", Htmseek::Section.load(it).setting("x").title }
  end

  # Both are of the whole installation, and the Settings page is for administrators only
  def test_the_intranet_is_closed_and_who_asks_has_a_name_that_says_nothing_of_the_owner
    core = Htmseek::Section.load(Htmseek::Core::SETTINGS)

    assert_equal [ "boolean", false, false, true ], core.setting("allow_intranet").to_h.values_at(:type, :default, :per_source, :wired)
    assert_equal [ "string", "web-page-reader/1.0", false, true ], core.setting("user_agent").to_h.values_at(:type, :default, :per_source, :wired)
  end

  def test_a_definition_that_does_not_hold_together
    assert_equal [ 'it has the unknown type "float"' ], setting("float", 1).problems
    assert_equal [ "it needs choices, a list of texts" ], setting("choice", "a").problems
    assert_equal [ "it has choices, which only a choice has" ], setting("string", "a", choices: %w[a]).problems
    assert_equal [ "it has a min or max, which only an integer has" ], setting("string", "a", min: 1).problems
    assert_equal [ "it has a min or max that is no whole number" ], setting("integer", 1, min: "1").problems
  end

  def test_a_default_must_be_possible
    assert_equal [ "default of it must be 3 or more" ], setting("integer", 1, min: 3).problems
    # 04:00 without quotes is a number to YAML
    assert_equal [ 'default of it must be a time such as "04:00"' ], setting("time", 14_400).problems
  end
end

class SectionTest < Minitest::Test
  include PluginFixtures

  def refused(text) = file_with(text) { |file| assert_raises(Htmseek::PluginError) { Htmseek::Section.load(file) }.message }

  def test_a_file_gives_typed_definitions
    limit = Htmseek::Section.load(PluginFixtures::FOLDER.join("shelf/config/settings.yml")).setting("limit")

    assert_equal [ "integer", 5, 1, 50, true, false ], [ limit.type, limit.default, limit.min, limit.max, limit.per_source, limit.restart ]
  end

  def test_what_is_wrong_is_said_with_the_file
    message = refused("section: a\ntitle: A\ngroup: Core\nkeys:\n  x: { typ: integer, default: 1 }\n")

    assert_match(%r{\ASettings file /.*settings\.yml: x has the unknown option typ; x has no type\z}, message)
  end

  def test_a_file_of_another_shape_is_refused
    assert_match(/does not say section/, refused("- a\n"))
    assert_match(/does not say section/, refused(""))
    assert_match(/keys is not a list/, refused("section: a\ntitle: A\ngroup: Core\nkeys: { x: 1 }\n"))
    assert_match(/unknown field extra/, refused("section: a\ntitle: A\ngroup: Core\nkeys: {}\nextra: 1\n"))
    assert_match(/group must be one of/, refused("section: a\ntitle: A\ngroup: Other\nkeys: {}\n"))
  end

  def test_a_file_that_cannot_be_read_is_refused
    assert_match(/no.yml: No such file/, assert_raises(Htmseek::PluginError) { Htmseek::Section.load("/nowhere/no.yml") }.message)
    assert_match(/Tried to load unspecified class/, refused("section: !ruby/object:Object {}\n"))
  end

  def test_an_impossible_default_is_refused
    assert_match(/default of x must be 3 or more/, refused("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: integer, default: 1, min: 3 } }\n"))
  end
end

class SettingsTest < Minitest::Test
  include PluginFixtures

  Settings = Htmseek::Settings

  def test_defaults_answer_typed
    assert_equal 5, Settings.get("shelf", "limit")
    assert_equal({ "limit" => 5, "dusty" => false, "order" => "title", "when_changed" => "replace", "when_deleted" => "forget", "reading_minutes" => 60, "reading_megabytes" => 100, "relook_limit" => 500 }, Settings.section("shelf"))
  end

  def test_without_the_application_nothing_is_saved
    none = Settings::Store::None.new

    assert_match(/shelf limit.*8.*me@example.org/, assert_raises(Settings::Unsaved) { Settings.set("shelf", "limit", "8", by: "me@example.org", store: none) }.message)
    assert_match(/shelf limit cannot be reset/, assert_raises(Settings::Unsaved) { Settings.reset("shelf", "limit", store: none) }.message)
    assert_equal 5, Settings.get("shelf", "limit", store: none)
  end

  def test_what_can_never_be_saved_is_refused
    assert_raises(Settings::Invalid) { Settings.set("shelf", "limit", "many", by: "me@example.org") }
    assert_raises(Settings::Unknown) { Settings.set("shelf", "colour", "red", by: "me@example.org") }
    assert_raises(Settings::Unknown) { Settings.reset("shelf", "colour") }
    assert_match(/named by an email address, not "me"/, assert_raises(Settings::Invalid) { Settings.set("shelf", "limit", "8", by: "me") }.message)
  end

  def test_the_environment_answers_first
    file_with("section: a\ntitle: A\ngroup: Core\nkeys: { x: { type: boolean, default: true, env: X } }\n") do |file|
      registry = registry(one: -> { it.settings file })

      assert_equal [ false, true ], [ { "X" => "false" }, {} ].map { |env| Settings.get("a", "x", registry:, env:) }
    end
  end

  def test_what_is_unknown_raises
    assert_raises(Settings::Unknown) { Settings.get("shelf", "colour") }
    assert_raises(Settings::Unknown) { Settings.get("nowhere", "limit") }
    assert_raises(Settings::Unknown) { Settings.section("nowhere") }
  end
end
