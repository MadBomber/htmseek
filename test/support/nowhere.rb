require "minitest"
require "sequel"

# Nothing is ever stored where no collection is, in the namespace Htmseek::NOWHERE: only what forgot
# Collection#within would be there. Looked at once, when the run is over, in the memory of the run and in
# that of each worker; what is found there fails the run.
class Nowhere < Minitest::AbstractReporter
  # Called by Minitest as a run begins, see Minitest.register_plugin
  def self.minitest_plugin_init(_options) = Minitest.reporter << new

  # @param workers [Integer] processes of the run; one has the memory of the run itself
  # @return [Array<String>] the databases that the run may have written to
  def self.urls(workers, env: ENV) = [ env.fetch("HTM_DATABASE__URL"), *(Array.new(workers) { WorkerMemory.new(it, env:).url } if workers > 1) ]

  # @param url [String] of a database
  # @return [Integer] memories that are nowhere; none in a database that is not there, as no worker used it
  def self.count(url)
    Sequel.connect(url) { it[:nodes].where(namespace: Htmseek::NOWHERE).count }
  rescue Sequel::DatabaseConnectionError => e
    raise unless e.message.include?("does not exist")

    0
  end

  # @param urls [#call] gives the databases, asked when the run is over
  # @param count [#call] see .count
  def initialize(urls: -> { Nowhere.urls(Workers.count) }, count: Nowhere.method(:count), io: $stdout)
    @urls  = urls
    @count = count
    @io    = io
  end

  # @return [Hash{String => Integer}] the name of each database that has memories nowhere => how many
  def left = @left ||= @urls.call.to_h { [ it[%r{[^/?]+(?=\?|\z)}], @count.call(it) ] }.select { |_, memories| memories.positive? }

  def passed? = left.empty?

  def report
    left.each { |database, memories| @io.puts "#{memories} memories of #{database} are in the namespace #{Htmseek::NOWHERE}, where nothing belongs: a test stored them without Collection#within." }
  end
end
