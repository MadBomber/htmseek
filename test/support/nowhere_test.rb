require "test_helper"

class NowhereTest < ActiveSupport::TestCase
  ENVIRONMENT = { "HTM_SERVICE__NAME" => "garden", "HTM_DATABASE__URL" => "postgresql://me@elsewhere/garden_test" }.freeze

  def reporter(counts, io = StringIO.new) = [ Nowhere.new(urls: -> { counts.keys }, count: counts.method(:fetch), io:), io ]

  test "the memory of the run is looked at, and with several workers each of theirs" do
    assert_equal %w[postgresql://me@elsewhere/garden_test], Nowhere.urls(1, env: ENVIRONMENT)
    assert_equal %w[garden_test garden_w0_test garden_w1_test], Nowhere.urls(2, env: ENVIRONMENT).map { it.split("/").last }
  end

  test "a run that left nothing there passes and says nothing" do
    reporter, io = reporter("postgresql://x/garden_test" => 0, "postgresql://x/garden_w0_test?sslmode=require" => 0)
    reporter.report

    assert_equal [ true, "" ], [ reporter.passed?, io.string ]
  end

  test "what is left there fails the run, and the database is named" do
    reporter, io = reporter("postgresql://x/garden_test" => 0, "postgresql://x/garden_w1_test?sslmode=require" => 2)
    reporter.report

    assert_not reporter.passed?
    assert_match(/\A2 memories of garden_w1_test are in the namespace htmseek-none/, io.string)
  end

  test "it counts in a database, and takes one that is not there for empty" do
    url = ENV.fetch("HTM_DATABASE__URL")

    assert_equal [ 0, 0 ], [ Nowhere.count(url), Nowhere.count(url.sub(%r{/[^/?]+(?=\?|\z)}, "/htmseek_no_such_database")) ]
  end
end
