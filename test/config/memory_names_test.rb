require "test_helper"

# config/htm.rb works out the memory's names from the environment
class MemoryNamesTest < ActiveSupport::TestCase
  test "the service and its database are pubmed_atlas unless named otherwise" do
    assert_equal({ "HTM_ENV" => "test", "HTM_SERVICE__NAME" => "pubmed_atlas",
                   "HTM_DATABASE__URL" => "postgresql://me@localhost:5432/pubmed_atlas_test" },
                 MemoryNames.for("RAILS_ENV" => "test", "USER" => "me"))
  end

  test "ATLAS_SERVICE_NAME names the service and begins the database's name" do
    names = MemoryNames.for("RAILS_ENV" => "test", "USER" => "me", "ATLAS_SERVICE_NAME" => "htmseek3")

    assert_equal "htmseek3", names["HTM_SERVICE__NAME"]
    assert_equal "postgresql://me@localhost:5432/htmseek3_test", names["HTM_DATABASE__URL"]
  end

  test "an empty ATLAS_SERVICE_NAME is no name" do
    assert_equal "pubmed_atlas", MemoryNames.for("ATLAS_SERVICE_NAME" => "")["HTM_SERVICE__NAME"]
  end

  test "without RAILS_ENV and USER it is the development database of postgres" do
    names = MemoryNames.for({})

    assert_equal "development", names["HTM_ENV"]
    assert_equal "postgresql://postgres@localhost:5432/pubmed_atlas_development", names["HTM_DATABASE__URL"]
  end

  test "ATLAS_DATABASE_URL is taken as it is, and HTM_DATABASE__URL is not looked at" do
    given = "postgresql://other@server:5433/htmseek3_test"

    assert_equal given, MemoryNames.for("ATLAS_DATABASE_URL" => given)["HTM_DATABASE__URL"]
    assert_match %r{localhost:5432/pubmed_atlas_}, MemoryNames.for("HTM_DATABASE__URL" => given)["HTM_DATABASE__URL"]
  end
end
