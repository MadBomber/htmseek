require "minitest"
require "fileutils"

# Tells whoever watches the run how far it is: "done total" in a file of the folder that
# TEST_PROGRESS_DIR names, as the quality board of the shared tasks reads it (asgard quality). The
# file is written beside and then moved into place, so that it is never read half written.
#
# One file for the whole run, by the process that began it: the workers get their tests from a
# queue and know no total of their own, and all their results come to this process anyway. So the
# sum over the files of the folder is right at every moment, with one worker or several.
#
# Without the setting nothing is written.
class ProgressFile < Minitest::AbstractReporter
  SETTING = "TEST_PROGRESS_DIR".freeze

  # Called by Minitest as a run begins, see Minitest.register_plugin
  def self.minitest_plugin_init(options, env: ENV)
    folder = env[SETTING].to_s
    Minitest.reporter << new(folder, total: total(Minitest::Runnable.runnables, options)) unless folder.empty?
  end

  # @param classes [Array<Class>] of tests
  # @param options [Hash] of the run: the tests that it names or leaves out are not all of them
  # @return [Integer] how many tests the run has
  def self.total(classes, options) = classes.sum { it.filter_runnable_methods(options).size }

  # @param folder [String]
  # @param total [Integer]
  # @param process [Integer] names the file
  def initialize(folder, total:, process: Process.pid)
    super()
    @file  = File.join(folder, "#{process}.txt")
    @total = total
    @done  = 0
  end

  def start = write

  def record(_result)
    @done += 1
    write
  end

  def passed? = true # the other reporters say how the run ends

  # @return [String] what is in the file
  def line = "#{@done} #{@total}"

  private
    # The file is for whoever watches. A folder that cannot be written to is no reason for a test to fail,
    # still less for the worker that reports it to end: the bar stands still, and the run goes on.
    def write
      FileUtils.mkdir_p(File.dirname(@file))
      File.write("#{@file}.tmp", line)
      File.rename("#{@file}.tmp", @file)
    rescue SystemCallError
      nil
    end
end
