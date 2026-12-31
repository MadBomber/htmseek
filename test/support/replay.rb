require "minitest"

# Runs the tests that a file names, in the order of the file, and no others: what one worker of a
# parallel run did, in one process. The failure log writes such a file for every worker in which a
# test failed, and says its name.
#
#   HTMSEEK_TEST_REPLAY=tmp/test_orders/20261228-201500-seed-33950-worker-2.txt SEED=33950 bundle exec minitest
#
# A worker runs the tests of a class one after the other, as Minitest hands them out, so the file
# has them class by class; the classes run in the order in which the file first names them.
# The seed is for what a test itself leaves to chance; the order is the file's whatever it is.
class Replay
  SETTING = "HTMSEEK_TEST_REPLAY".freeze

  # Minitest goes through the classes another way than this knows
  class Unknown < StandardError; end

  # Minitest's way through the classes of the tests, which it mixes by the seed. Its list of them is
  # left as it is: every class of tests puts itself on it as it is defined.
  module Suites
    def run_all_suites(reporter, options)
      Replay.now ? Replay.now.classes(Minitest::Runnable.runnables).map { it.run_suite(reporter, options) } : super
    end
  end

  # Minitest asks each class for its tests. A class without a name is in no file: its tests are its own,
  # for who asks it, and the run leaves it out all the same (Suites)
  module Tests
    def runnable_methods = Replay.now && name ? Replay.now.tests(name, super) : super
  end

  class << self
    # @return [Replay, nil] what this process runs again
    attr_accessor :now

    # @param env [Hash{String => String}]
    # @return [Boolean] whether a file is named
    def asked?(env = ENV) = env[SETTING].to_s.strip != ""

    # Takes the order of the file that the environment names, if it names one
    #
    # @param root [String, Pathname] the checkout, which a relative name starts at
    # @return [Replay, nil]
    def begin!(env = ENV, root:)
      return unless asked?(env)

      put_in(Minitest.singleton_class)
      Minitest::Test.singleton_class.prepend(Tests) unless Minitest::Test.singleton_class.include?(Tests)
      @now = new(File.readlines(File.expand_path(env[SETTING].strip, root), chomp: true))
    end

    # @return [void]
    def end! = @now = nil

    # Puts the order where Minitest goes through the classes
    #
    # @param minitest [Class] Minitest's own
    # @raise [Unknown] when it has no such way: the order would be the seed's, and nothing would say so
    def put_in(minitest)
      unless minitest.method_defined?(:run_all_suites) || minitest.private_method_defined?(:run_all_suites)
        raise Unknown, "#{SETTING}: this Minitest does not go through the classes of the tests with run_all_suites, so their order cannot be given. No test was run."
      end

      minitest.prepend(Suites) unless minitest.include?(Suites)
    end

    # Called by Minitest as a run begins: says that this is not the whole run, and which tests of the file it will not run
    def minitest_plugin_init(_options, env: ENV)
      announce(now, Minitest::Runnable.runnables, env[SETTING].to_s.strip) if now
    end

    # @param replay [Replay]
    # @param all [Array<Class>] that Minitest knows
    # @param file [String] as it was named
    # @return [void] and not at all when no test of the file is left: a run of nothing would pass
    def announce(replay, all, file)
      gone = replay.missing(all)
      $stderr.puts replay.said(all, file)
      $stderr.puts "#{gone.size} tests of #{SETTING} are not among those of this run, and are left out: #{gone.first(5).join(", ")}#{" …" if gone.size > 5}" if gone.any?
      abort "No test was run. Unset #{SETTING} for the whole suite." if replay.count(all).zero?
    end
  end

  # @param names [Array<String>] such as "ResultSetTest#test_what_the_words_find", in the order to run them
  def initialize(names)
    @tests = names.reject(&:empty?).map { it.split("#", 2) }.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
  end

  # @param all [Array<Class>] that Minitest knows
  # @return [Array<Class>] those of the file, in its order
  def classes(all) = all.select { @tests.key?(it.name) }.sort_by { @tests.keys.index(it.name) }

  # @param klass [String] the name of a class of tests
  # @param all [Array<String>] its tests
  # @return [Array<String>] those of the file, in its order
  def tests(klass, all) = @tests.fetch(klass, []) & all

  # @param all [Array<Class>] that Minitest knows
  # @return [Integer] how many tests of the file the run has
  def count(all) = @tests.sum { |klass, tests| tests.size } - missing(all).size

  # @param file [String] as it was named
  # @return [String] the line that every such run begins with
  def said(all, file) = "Replay: only #{count(all)} tests, from #{file} (#{SETTING})."

  # @param all [Array<Class>] that Minitest knows
  # @return [Array<String>] names in the file that no test has: another set of plugins, or another commit
  def missing(all)
    there = all.to_h { [ it.name, it.public_instance_methods.map(&:to_s) ] }
    @tests.flat_map { |klass, tests| (tests - there.fetch(klass, [])).map { "#{klass}##{it}" } }
  end
end
