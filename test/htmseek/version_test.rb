require "test_helper"

# HTMseek's version, and that it stays on the line of the htm gem it runs on
class VersionTest < ActiveSupport::TestCase
  test "the version is three numbers" do
    assert_match(/\A\d+\.\d+\.\d+\z/, Htmseek::VERSION)
  end

  test "the line of a version is its first two numbers" do
    assert_equal "0.4", Htmseek.line("0.4.2")
    assert_equal "1.12", Htmseek.line(Gem::Version.new("1.12.0"))
  end

  test "HTMseek is on the line of the htm it runs on" do
    assert_equal Htmseek.line(HTM::VERSION), Htmseek.line(Htmseek::VERSION)
  end

  test "the Gemfile holds htm to that line" do
    gemfile = File.read(Rails.root.join("Gemfile"))

    assert_includes gemfile, %(gem "htm", "~> #{Htmseek.line(Htmseek::VERSION)}.0")
  end

  test "the changelog has an entry for the version" do
    assert_match(/^## \[#{Regexp.escape(Htmseek::VERSION)}\]/, File.read(Rails.root.join("CHANGELOG.md")))
  end
end
