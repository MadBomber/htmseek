require "test_helper"

class PluginsHelperTest < ActionView::TestCase
  test "what is gone, and what that means" do
    missing = ->(what, users) { missing_plugin(Installed::Missing.new(what:, name: "sea", users:)) }
    assert_equal "The plugin of sea sources is not installed: Buoys is not read.", missing.call(:source, %w[Buoys])
    assert_equal "The plugin of the domain sea is not installed: A and B are read as General.", missing.call(:domain, %w[A B])
  end

  test "the settings are a link for an administrator only" do
    section = Htmseek.registry.settings.first
    Current.stub(:user, User.new(admin: true)) { assert_includes settings_of(section), "/settings/#{section.name}" }
    Current.stub(:user, User.new(admin: false)) { assert_equal section.title, settings_of(section) }
  end
end
