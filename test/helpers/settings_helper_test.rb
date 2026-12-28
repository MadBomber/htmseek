require "test_helper"

class SettingsHelperTest < ActionView::TestCase
  include SettingsHelper

  def definition(type, **) = Htmseek::Setting.new(key: "it", type:, default: nil, **)

  def control(type, value, blank: nil, **) = Nokogiri::HTML5.fragment(setting_control("f", definition(type, **), value, blank:))

  test "a field for each type" do
    assert_equal [ "number", "3", "1", "9" ], control("integer", 3, min: 1, max: 9).at("input").then { |field| %w[type value min max].map { field[it] } }
    assert_equal "time", control("time", "04:00").at("input")["type"]
    assert_equal "text", control("string", "x").at("input")["type"]
    assert_equal "q", control("choice", "q", choices: %w[p q]).at("option[selected]").text
    assert control("boolean", true).at("input[type=checkbox][checked]")
    assert_not control("boolean", false).at("input[type=checkbox][checked]")
  end

  test "a field that may be left empty says what that means" do
    assert_equal "As said", control("boolean", nil, blank: "As said").at("option[value='']").text
    assert_equal "Off", control("boolean", false, blank: "As said").at("option[selected]").text
    assert_equal "As said", control("choice", nil, choices: %w[p], blank: "As said").at("option[value='']").text
    field = control("integer", nil, blank: "As said").at("input")
    assert_equal [ "As said", nil ], [ field["placeholder"], field["required"] ]
  end

  test "values in words" do
    assert_equal %w[On Off empty 3], [ true, false, "", 3 ].map { Htmseek::Settings::Field.words(it) }
  end

  test "the fields of a source's own values" do
    source = Source.new(collection_id: make_collection.id, kind: "shelf", overrides: { "order" => "year" })
    render "settings/overrides", source: source
    assert_select "fieldset.own select[name='source[own_settings][order]'] option[selected]", "year"
    assert_select "select[name='source[own_settings][when_changed]'] option[value='']", "As the settings say: replace"
    assert_select "[name='source[own_settings][limit]']", 0
    assert_select "[name='source[own_settings][dusty]']", 0
    render "settings/overrides", source: source, except: []
    assert_select "input[name='source[own_settings][limit]'][placeholder='As the settings say: 5']"
  end

  test "none for a source without its plugin" do
    render "settings/overrides", source: Source.new(kind: "waves")
    assert_select "fieldset", 0
  end
end
