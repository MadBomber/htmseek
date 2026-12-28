require "test_helper"

class PluginsHelperTest < ActionView::TestCase
  test "the settings are a link for an administrator only" do
    section = Htmseek.registry.settings.first
    Current.stub(:user, User.new(admin: true)) { assert_includes settings_of(section), "/settings/#{section.name}" }
    Current.stub(:user, User.new(admin: false)) { assert_equal section.title, settings_of(section) }
  end
end
