# frozen_string_literal: true

require_relative "../test_helper" # HTM, which reads the profiles
require_relative "plugin_helper"

class GardenDomainTest < Minitest::Test
  include Htmseek::Contracts::Domain

  def domain = Htmseek::Garden::DOMAIN
end

class GeneralDomainTest < Minitest::Test
  include Htmseek::Contracts::Domain

  def domain = Htmseek::Core::GENERAL

  def test_every_kind_of_the_profile_has_a_place = assert_equal(profile.type_names, domain.kinds.select(&:place).map(&:type))
end

class DomainFolderInHtmTest < Minitest::Test
  def test_htm_reads_every_profile_from_the_folder
    Dir.mktmpdir do |into|
      folder = Htmseek::DomainFolder.build([ Htmseek::Core::GENERAL, Htmseek::Garden::DOMAIN ], into:)

      assert_equal %w[plant pest soil], HTM::Domain.merged(%w[garden], path: folder.to_s).type_names
      assert_includes HTM::Domain.merged(%w[general], path: folder.to_s).type_names, "person"
    end
  end
end

class ContractsAndHtmTest < Minitest::Test
  def test_htm_is_out_of_reach_while_an_enricher_works
    assert_raises(Htmseek::Contracts::Forbidden) { Htmseek::Contracts.without_memory { HTM.db } }
    assert_raises(Htmseek::Contracts::Forbidden) { Htmseek::Contracts.without_memory { HTM.new(robot_name: "x") } }
  end
end
