# frozen_string_literal: true

require_relative "plugin_helper"

class DomainFolderTest < Minitest::Test
  Folder = Htmseek::DomainFolder

  def setup    = @root = Pathname(Dir.mktmpdir)
  def teardown = @root.rmtree

  # A domain with a folder of its own that holds one profile
  def domain(name, profile: name, text: "name: #{profile}", profiles: [ profile ])
    dir = @root.join(name).tap(&:mkpath)
    dir.join("#{profile}.yml").write(text)
    Htmseek::Domain.new(name:, title: name, profiles:, profile_dir: dir)
  end

  def into = @root.join("tmp/domains")

  def test_the_profiles_of_all_plugins_come_together
    folder = Folder.build([ Htmseek::Core::GENERAL, domain("sea"), domain("land") ], into:)

    assert_equal %w[land.yml sea.yml], folder.children.map { it.basename.to_s }.sort
    assert_equal "name: sea", folder.join("sea.yml").read
    assert_equal [ folder ], into.children, "no draft must be left"
  end

  def test_the_same_content_is_the_same_folder_and_a_change_another
    first = Folder.build([ domain("sea") ], into:)

    assert_equal first, Folder.build([ domain("sea") ], into:)
    refute_equal first, Folder.build([ domain("sea", text: "name: sea\n# changed") ], into:)
  end

  def test_the_name_of_a_file_counts_too
    files = Folder.files([ domain("sea") ])

    refute_equal Folder.digest(files), Folder.digest(files.transform_keys { "x.yml" })
  end

  def test_no_plugin_with_profiles_gives_an_empty_folder = assert_empty(Folder.build([ Htmseek::Core::GENERAL ], into:).children)

  def test_two_plugins_with_one_file_name_are_refused
    error = assert_raises(Htmseek::PluginError) { Folder.files([ domain("sea", profile: "water"), domain("lake", profile: "water") ]) }

    assert_match(%r{sea/water.yml and .*lake/water.yml}, error.message)
  end

  def test_two_domains_of_one_plugin_may_share_a_folder
    sea = domain("sea")

    assert_equal %w[sea.yml], Folder.files([ sea, sea.with(name: "ocean") ]).keys
  end

  def test_a_file_must_not_take_the_place_of_a_profile_another_domain_uses
    error = assert_raises(Htmseek::PluginError) { Folder.files([ Htmseek::Core::GENERAL, domain("sea", profile: "general") ]) }

    assert_match(/takes the place of HTM's profile general, which the domain general uses/, error.message)
  end

  def test_another_process_may_be_faster
    files  = Folder.files([ domain("sea") ])
    folder = into.join("done").tap(&:mkpath)
    folder.join("sea.yml").write("theirs")
    Folder.fill(folder, files)

    assert_equal "theirs", folder.join("sea.yml").read
    assert_equal [ folder ], into.children
  end
end
