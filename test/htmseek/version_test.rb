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

    # The third number is the first htm that has what HTMseek asks of it
    assert_match(/^gem "htm", "~> #{Regexp.escape(Htmseek.line(Htmseek::VERSION))}\.\d+"/, gemfile)
  end

  test "the Gemfile holds the plugins that come with HTMseek to that line, as they are released" do
    lines = File.read(Rails.root.join("Gemfile"))[/^group :plugins do\n(.*?)^end/m, 1].lines(chomp: true)

    assert_equal %w[authors biomedical files obsidian pubmed web], lines.filter_map { it[/gem "htmseek-(\w+)"/, 1] }
    lines.each { assert_match(/"~> #{Regexp.escape(Htmseek.line(Htmseek::VERSION))}\.\d+"\z/, it) }
  end

  test "the changelog has an entry for the version" do
    assert_match(/^## \[#{Regexp.escape(Htmseek::VERSION)}\]/, File.read(Rails.root.join("CHANGELOG.md")))
  end
end
