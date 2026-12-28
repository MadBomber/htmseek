require "test_helper"

# Saved settings, in the table, and what reads them
class SettingsTableTest < ActiveSupport::TestCase
  Settings = Htmseek::Settings
  WHO      = "me@example.org"

  def set(key, value, section: "core") = Settings.set(section, key, value, by: WHO)

  test "a saved value is read from the next read, with who and when" do
    assert_equal 60, Settings.get("core", "graph_limit")
    set("graph_limit", "80")
    set("graph_limit", 90)
    assert_equal 90, Settings.get("core", "graph_limit")
    assert_equal 90, Settings.section("core")["graph_limit"]
    row = Setting.first(section: "core", key: "graph_limit")
    assert_equal [ 90, WHO, 1 ], [ row.value, row.updated_by, Setting.where(section: "core").count ]
    assert_operator row.updated_at, :>=, row.created_at
  end

  test "each type comes back as it was" do
    { "offer_forget" => false, "default_theme" => "light", "whole_up_to" => 2000, "ask_model" => "other" }.each do |key, value|
      set(key, value)
      assert_equal value, Settings.get("core", key)
    end
  end

  test "reset goes back to the default, and only that key" do
    set("graph_limit", 80)
    set("whole_up_to", 2000)
    Settings.reset("core", "graph_limit")
    assert_equal [ 60, 2000 ], [ Settings.get("core", "graph_limit"), Settings.get("core", "whole_up_to") ]
  end

  test "a source's own value comes before the saved one" do
    source = Source.create(collection_id: make_collection.id, kind: "shelf", name: "Main", where: "main", every_hours: 24)
    set("limit", 7, section: "shelf")
    assert_equal [ 7, 7 ], [ source.settings["limit"], source.limit ]
    source.own_settings = { limit: "3", order: "year", when_deleted: "keep", dusty: "true" }
    source.save
    source.refresh
    assert_equal({ "limit" => 3, "order" => "year", "when_deleted" => "keep" }, source.overrides.to_h)
    assert_equal [ 3, "year", "keep", "replace", false ], source.settings.values_at("limit", "order", "when_deleted", "when_changed", "dusty")
    assert_equal 3, source.attached.settings["limit"]
    source.own_settings = { limit: "", order: "", when_deleted: "" }
    assert_empty source.overrides.to_h
  end

  test "a source cannot have what does not fit, or what is for all" do
    source = Source.new(collection_id: make_collection.id, kind: "shelf", name: "Main", where: "main", every_hours: 24, overrides: { "limit" => 99, "dusty" => true })
    assert_not source.valid?
    assert_equal [ "Limit must be 50 or less", "Dusty cannot be set for one source" ].sort, source.errors.full_messages.sort
  end

  test "what was saved for a plugin that is gone is kept" do
    Settings::Store::Table.new(-> { Setting }).write("opinions", "depth", 3, by: WHO)
    assert_raises(Settings::Unknown) { Settings.get("opinions", "depth") }
    set("graph_limit", 80)
    Settings.reset("core", "graph_limit")
    assert_equal 3, Setting.first(section: "opinions", key: "depth").value
  end

  test "the core's waits are settings" do
    assert_equal [ 1.hour, 5.minutes ], [ Reading.lost_after, ImportQueue.pause ]
    set("reading_lost_minutes", 10)
    set("import_pause_minutes", 2)
    assert_equal [ 10.minutes, 2.minutes ], [ Reading.lost_after, ImportQueue.pause ]
  end
end
