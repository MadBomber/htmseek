require_relative "replay"

# How many processes run the tests. Each has a memory and SQLite files of its own (WorkerMemory, and
# Rails for its own databases), so the tests of one never see what those of another write.
#
# HTMSEEK_TEST_WORKERS=1 is the suite as it was before: one process, the database of the service name.
# Rails' own PARALLEL_WORKERS is not looked at: it would also split a run of a single file.
# What one worker did is run again in one process, whatever the setting says (Replay).
class Workers
  SETTING = "HTMSEEK_TEST_WORKERS".freeze
  # Measured on twelve cores, see DECISIONS.md, "The suite in parallel": more gain little, and two or
  # three runs side by side still have a core for each process
  DEFAULT = 4

  # Not a number of processes
  class Unclear < ArgumentError; end

  # @param env [Hash{String => String}]
  # @return [Integer] 1 or more
  # @raise [Unclear]
  def self.count(env = ENV)
    return 1 if Replay.asked?(env)

    said = env[SETTING].to_s.strip
    return DEFAULT if said.empty?

    Integer(said, 10, exception: false)&.then { it if it.positive? } ||
      raise(Unclear, "#{SETTING} is the number of processes that run the tests, 1 or more, not #{said.inspect}. No test was run.")
  end
end
