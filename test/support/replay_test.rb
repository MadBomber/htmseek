require "test_helper"
require "tmpdir"

class ReplayTest < ActiveSupport::TestCase
  # Classes of tests that note what ran
  def classes(ran)
    { "LeafTest" => %i[test_a test_b test_c], "RootTest" => %i[test_d test_e], "SeedTest" => %i[test_f] }.map do |name, tests|
      Class.new(Minitest::Test) do
        define_singleton_method(:name) { name }
        tests.each { |test| define_method(test) { ran << "#{name}##{test}" } }
      end
    end
  end

  # Minitest's own way through the classes and their tests, with the order of a file
  def run_in(order, seed: 3)
    ran, all, before = [], [], Replay.now
    was, Minitest.seed = Minitest.seed, seed
    Dir.mktmpdir do |root|
      File.write(File.join(root, "order.txt"), order.join("\n"))
      Replay.begin!({ Replay::SETTING => "order.txt" }, root:)
      all.concat(classes(ran)) # after the order was taken, as the classes of a run are: Minitest has to know them all the same
      Replay.now.classes(Minitest::Runnable.runnables).each { |one| one.runnable_methods.each { one.new(it).run } }
      yield Replay.now, all if block_given?
    end
    ran
  ensure
    Replay.now = before
    Minitest.seed = was
    Minitest::Runnable.runnables.reject! { all.include?(it) }
  end

  test "the tests of the file run in its order, whatever the seed, and no others" do
    order = %w[RootTest#test_e RootTest#test_d LeafTest#test_c LeafTest#test_a]
    assert_equal [ order ] * 3, [ 1, 2, 77 ].map { run_in(order, seed: it) }
  end

  test "a file is asked for by its name, and by nothing else" do
    assert_equal [ true, false, false, false ], [ { Replay::SETTING => "x" }, { Replay::SETTING => " " }, { Replay::SETTING => "" }, {} ].map { Replay.asked?(it) }
  end

  test "names that no test has are told, and the others run" do
    run_in(%w[LeafTest#test_b GoneTest#test_x SeedTest#test_gone SeedTest#test_f]) do |replay, all|
      assert_equal %w[GoneTest#test_x SeedTest#test_gone], replay.missing(all)
      assert_empty Replay.new(%w[LeafTest#test_a]).missing(all)
    end => ran
    assert_equal %w[LeafTest#test_b SeedTest#test_f], ran
  end

  test "without a file the tests are Minitest's, in its order" do
    assert_nil Replay.begin!({}, root: Rails.root)
    assert_nil Replay.now unless Replay.asked?
    one = classes([]).first
    assert_equal %w[test_a test_b test_c], one.runnable_methods.sort
    assert_includes Minitest::Runnable.runnables, self.class
  end

  test "the failure log's file is read as it was written" do
    result = Minitest::Result.new("test_what, with a comma # and a hash").tap { it.klass = "LeafTest" }
    replay = Replay.new([ FailureLog.name(result) ])
    assert_equal [ "test_what, with a comma # and a hash" ], replay.tests("LeafTest", [ "test_a", result.name ])
  end
end
