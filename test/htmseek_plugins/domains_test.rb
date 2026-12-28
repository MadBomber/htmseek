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

# An enricher that reads or writes the memory is found out, however it goes about it
class ContractsAndHtmTest < Minitest::Test
  Contracts = Htmseek::Contracts

  def refused(&) = assert_raises(Contracts::Forbidden) { Contracts.without_memory(&) }

  def test_htm_itself
    refused { HTM.db }
    refused { HTM.new(robot_name: "x") }
  end

  def test_the_models_and_the_database_they_already_have
    database = HTM.db
    refused { HTM::Models::Node.first }
    refused { HTM::Models::Tag.where(name: "contract:x").delete }
    refused { database[:nodes].where(id: -1).update(content: "x") }
    refused { database.transaction { nil } }
  end

  def test_the_accounts_and_the_jobs
    refused { User.count }
    refused { User.connection_pool }
    refused { Collection.first }
  end

  def test_another_connection = refused { Sequel.connect(HTM.db.opts[:uri] || HTM.db.opts) }

  def test_hiding_the_refusal_does_not_help
    refused do
      HTM::Models::Node.first
    rescue Exception # rubocop:disable Lint/RescueException
      nil
    end
  end

  def test_the_memory_is_there_again_afterwards
    refused { HTM.db }

    assert_kind_of Integer, HTM::Models::Node.count
  end
end

class DomainOnAnotherPluginsProfileTest < Minitest::Test
  include Htmseek::Contracts::Domain

  def domain  = Htmseek::Domain.new(name: "allotment", title: "Allotment", profiles: %w[garden general])
  def domains = [ domain, Htmseek::Garden::DOMAIN ]
end
