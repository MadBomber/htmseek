require "minitest"
require "fileutils"
require "open3"

# Keeps what failed in a file that no later run writes over: tmp/test_failures.log.
# test_output.txt of the gate is that of the last run only, and a test that fails once
# in twenty runs is known by nothing else. Runs that pass leave nothing.
class FailureLog < Minitest::AbstractReporter
  FILE    = "tmp/test_failures.log"
  SOURCES = "{app,config,lib,plugins,test}/**/*.{rb,rake,yml,json,jsonl,js,mjs,erb}"
  LONGEST = 4000 # characters of a message

  # Called by Minitest as a run begins, see Minitest.register_plugin
  def self.minitest_plugin_init(options) = Minitest.reporter << new(seed: options[:seed])

  # @param root [String, Pathname] the checkout
  # @param about [Hash] what else to tell of the run
  def initialize(root: Rails.root, **about)
    super()
    @root   = root.to_s
    @about  = about
    @failed = []
    @count  = 0
  end

  def start = @started = Time.now

  # @param result [Minitest::Result]
  def record(result)
    @count += 1
    @failed << result unless result.passed? || result.skipped?
  end

  def passed? = true # the other reporters say how the run ends

  def report
    return if @failed.empty?

    file = File.join(@root, FILE)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, "#{[ head, *@failed.map { told(it) } ].join("\n\n")}\n\n", mode: "a")
  end

  # @return [Array<String>] files that somebody wrote while the tests ran: they may have been read half way
  def changed = Dir.glob(SOURCES, base: @root).select { File.mtime(File.join(@root, it)) > @started }.sort

  private
    def head
      about = { **@about, head: git("rev-parse", "--short", "HEAD"), uncommitted: git("status", "--porcelain").lines.size,
                database: ENV["HTM_DATABASE__URL"].to_s[%r{[^/]+\z}], plugins: ENV["HTMSEEK_PLUGINS"]&.then { it.empty? ? "none" : it } || "all" }
      [ "#{"=" * 20} #{@started.strftime("%F %T %Z")} to #{Time.now.strftime("%T")}: #{@failed.size} of #{@count} failed",
        about.map { |name, value| "#{name} #{value}" }.join(", "),
        ("written while they ran: #{changed.join(", ")}" if changed.any?) ].compact.join("\n")
    end

    def told(result) = "#{result.class_name}##{result.name}\n#{result.failures.map { "#{it.result_label}: #{it.message}\n  at #{it.location}" }.join("\n").truncate(LONGEST)}"

    def git(*words) = Open3.capture2e("git", *words, chdir: @root).first.strip
end
