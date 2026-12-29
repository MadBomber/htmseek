require "minitest"
require "fileutils"
require "open3"
require_relative "replay"

# Keeps what failed in a file that no later run writes over: tmp/test_failures.log.
# test_output.txt of the gate is that of the last run only, and a test that fails once
# in twenty runs is known by nothing else. Runs that pass leave nothing.
#
# In a parallel run the workers' results all come to this one, in the process that began the run,
# so there is one entry for a run whichever worker a test failed in. Which tests a worker gets is
# another matter each time, so the entry names the worker and a file with what it ran, in its
# order, up to the last test that failed: Replay runs that again.
class FailureLog < Minitest::AbstractReporter
  FILE    = "tmp/test_failures.log"
  ORDERS  = "tmp/test_orders"
  SOURCES = "{app,config,lib,plugins,test}/**/*.{rb,rake,yml,json,jsonl,js,mjs,erb}"
  LONGEST = 4000 # characters of a message

  # Says on every result which worker ran the test; nothing in a run of one process. On the result
  # and not on the test: a class of tests may have a method of that name itself
  module ByWorker
    def from(test) = super.tap { |result| ActiveSupport::TestCase.parallel_worker_id&.then { result.metadata[:worker] = it } }
  end

  # Called by Minitest as a run begins, see Minitest.register_plugin
  def self.minitest_plugin_init(options) = Minitest.reporter << new(seed: options[:seed])

  # @param result [Minitest::Result]
  # @return [Integer, nil] the worker that ran it
  def self.worker(result) = (result.metadata[:worker] if result.metadata?)

  # @param result [Minitest::Result]
  # @return [String] as Replay reads it
  def self.name(result) = "#{result.class_name}##{result.name}"

  # @param root [String, Pathname] the checkout
  # @param about [Hash] what else to tell of the run
  def initialize(root: Rails.root, **about)
    super()
    @root   = root.to_s
    @about  = about
    @failed = []
    @ran    = Hash.new { |all, worker| all[worker] = [] } # a worker's results come in the order it ran them
  end

  def start = @started = Time.now

  # @param result [Minitest::Result]
  def record(result)
    @ran[self.class.worker(result)] << self.class.name(result)
    @failed << result unless result.passed? || result.skipped?
  end

  # @return [Integer] the processes that ran tests: the workers, or the one that began the run
  def workers = @ran.keys.compact.size.nonzero? || 1

  def passed? = true # the other reporters say how the run ends

  def report
    return if @failed.empty?

    file = File.join(@root, FILE)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, "#{[ head, *orders.map { |worker, order| again(worker, order) }, *@failed.map { told(it) } ].join("\n\n")}\n\n", mode: "a")
  end

  # @return [Hash{Integer => Array<String>}] for each worker that had a failure, what it ran up to its last one
  def orders
    @failed.group_by { self.class.worker(it) }.except(nil).sort.to_h do |worker, failed|
      [ worker, @ran[worker].take(failed.map { @ran[worker].rindex(self.class.name(it)) }.max + 1) ]
    end
  end

  # @return [Array<String>] files that somebody wrote while the tests ran: they may have been read half way
  def changed = Dir.glob(SOURCES, base: @root).select { File.mtime(File.join(@root, it)) > @started }.sort

  private
    def head
      about = { **@about, workers:, head: git("rev-parse", "--short", "HEAD"), uncommitted: git("status", "--porcelain").lines.size,
                database: ENV["HTM_DATABASE__URL"].to_s[%r{[^/]+\z}], plugins: ENV["HTMSEEK_PLUGINS"]&.then { it.empty? ? "none" : it } || "all" }
      [ "#{"=" * 20} #{@started.strftime("%F %T %Z")} to #{Time.now.strftime("%T")}: #{@failed.size} of #{@ran.sum { it.last.size }} failed",
        about.map { |name, value| "#{name} #{value}" }.join(", "),
        ("written while they ran: #{changed.join(", ")}" if changed.any?) ].compact.join("\n")
    end

    # Writes down what a worker ran, and says how to run that again
    #
    # @return [String]
    def again(worker, order)
      file = File.join(ORDERS, "#{@started.strftime("%Y%m%d-%H%M%S")}-seed-#{@about[:seed]}-worker-#{worker}.txt")
      FileUtils.mkdir_p(File.join(@root, ORDERS))
      File.write(File.join(@root, file), "#{order.join("\n")}\n")
      "worker #{worker} ran #{order.size} tests up to its last failure. The same tests in the same order, in one process: " \
        "#{Replay::SETTING}=#{file} SEED=#{@about[:seed]}, with the plugins named above and the command of this run"
    end

    def told(result) = "#{self.class.name(result)}#{self.class.worker(result)&.then { " (worker #{it})" }}\n#{result.failures.map { "#{it.result_label}: #{it.message}\n  at #{it.location}" }.join("\n").truncate(LONGEST)}"

    def git(*words) = Open3.capture2e("git", *words, chdir: @root).first.strip
end

Minitest::Result.singleton_class.prepend(FailureLog::ByWorker)
