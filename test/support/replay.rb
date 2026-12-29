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

  # Minitest's way through the classes of the tests, which it mixes by the seed. Its list of them is
  # left as it is: every class of tests puts itself on it as it is defined.
  module Suites
    def run_all_suites(reporter, options)
      Replay.now ? Replay.now.classes(Minitest::Runnable.runnables).map { it.run_suite(reporter, options) } : super
    end
  end

  # Minitest asks each class for its tests
  module Tests
    def runnable_methods = Replay.now ? Replay.now.tests(name, super) : super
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

      Minitest.singleton_class.prepend(Suites) unless Minitest.singleton_class.include?(Suites)
      Minitest::Test.singleton_class.prepend(Tests) unless Minitest::Test.singleton_class.include?(Tests)
      @now = new(File.readlines(File.expand_path(env[SETTING].strip, root), chomp: true))
    end

    # @return [void]
    def end! = @now = nil

    # Called by Minitest as a run begins: says which tests of the file it will not run
    def minitest_plugin_init(_options)
      gone = now&.missing(Minitest::Runnable.runnables) || []
      warn "#{gone.size} tests of #{SETTING} are not among those of this run, and are left out: #{gone.first(5).join(", ")}#{" …" if gone.size > 5}" if gone.any?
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
  # @return [Array<String>] names in the file that no test has: another set of plugins, or another commit
  def missing(all)
    there = all.to_h { [ it.name, it.public_instance_methods.map(&:to_s) ] }
    @tests.flat_map { |klass, tests| (tests - there.fetch(klass, [])).map { "#{klass}##{it}" } }
  end
end
