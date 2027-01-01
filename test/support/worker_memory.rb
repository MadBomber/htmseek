require "pg"
require_relative "one_run"

# The memory of one worker of a parallel run: a PostgreSQL database of its own beside that of the
# service name, <service>_w<number>_<environment>, such as htmseek_w2_test. It is made when it is
# missing, kept from run to run, and filled anew for every run: a run that was killed may have left
# anything in it, and filling it takes less than a second.
#
# The lock of the run (OneRun) is on the database of the service name and covers these: nobody gets
# to them under another name, because a service name that ends like a worker's is refused.
class WorkerMemory
  # A service name that is a worker's
  WORKER = /_w\d+\z/

  # What Rails makes of the SQLite files of the test environment for a worker, and what SQLite keeps beside
  # them: storage/test.sqlite3_3, storage/test_queue.sqlite3_3-wal. No other environment's, and no number
  # that a worker cannot have, such as a date that somebody put behind a copy.
  FILE = /\Atest(_[a-z]+)?\.sqlite3_\d{1,3}(-shm|-wal|-journal)?\z/

  # The database at hand is not the worker's
  class Elsewhere < StandardError; end

  # @param env [Hash{String => String}]
  # @return [String, nil] why no run may have this service name
  def self.refusal(env = ENV)
    service = env["HTM_SERVICE__NAME"].to_s
    return unless service.match?(WORKER)

    "The service name #{service} is that of a worker of #{service.sub(WORKER, "")}: its database belongs to the test runs of that name. " \
      "Choose another HTMSEEK_SERVICE_NAME. No test was run."
  end

  # @param service [String]
  # @param environment [String]
  # @return [Regexp] the names of all workers' databases of the service
  def self.names(service, environment = "test") = /\A#{Regexp.escape(service)}_w\d+_#{Regexp.escape(environment)}\z/

  # @param server [PG::Connection] to any database of the server
  # @return [Array<String>] the workers' databases that are there, in the order of their numbers
  def self.left(server, service, environment = "test")
    server.exec("SELECT datname FROM pg_database").column_values(0).grep(names(service, environment)).sort_by { it[/_w(\d+)_/, 1].to_i }
  end

  # @return [Array<String>] the SQLite files that Rails made for the workers, with what SQLite keeps beside them
  def self.files(root = Rails.root)
    Dir.children(File.join(root, "storage")).grep(FILE).sort.map { "storage/#{it}" }
  rescue Errno::ENOENT
    []
  end

  # Holds both locks of a test run (OneRun) for as long as the block takes, and lets go of them
  #
  # @param url [String] of the database of the service name
  # @param root [Pathname] the checkout
  # @raise [OneRun::Taken] when a test run is under way there
  def self.alone(url, root, &) = OneRun.alone(OneRun::Checkout.new(Pathname(root).join("tmp/test_run.lock")), OneRun::Database.new(url), &)

  # Drops the workers' databases. One that is in use stays, and PostgreSQL says so.
  #
  # @param names [Array<String>]
  # @return [Array<String>] a line for each
  def self.drop(server, names)
    names.map do |name|
      server.exec("DROP DATABASE #{server.quote_ident(name)}") && "dropped #{name}"
    rescue PG::ObjectInUse => e
      "kept #{name}: #{e.message.lines.first.strip}"
    end
  end

  # For the rake task: what is there, and what became of it. Nothing is taken away beside a test run of
  # the service name or of the checkout: it is asked for the run's locks first, and has them meanwhile.
  #
  # @param drop [Boolean] takes them away
  # @return [String] what to tell
  def self.task(drop: false, env: ENV, root: Rails.root)
    service, url = env.fetch("HTM_SERVICE__NAME"), env.fetch("HTM_DATABASE__URL")
    server = PG.connect(url)
    names, files = left(server, service), files(root)
    return "No worker of #{service} has left a database or a file." if names.empty? && files.empty?
    return [ *names, *files, "DROP=1 removes them. They are kept for the next parallel run otherwise." ].join("\n") unless drop

    alone(url, root) { [ *drop(server, names), *files.each { File.delete(File.join(root, it)) }.map { "deleted #{it}" } ].join("\n") }
  rescue OneRun::Taken => e
    "#{e.message}\nNothing was removed."
  ensure
    server&.close
  end

  # Makes the databases of the workers that are missing. One after the other, before the workers
  # are there: PostgreSQL copies its template for each, and refuses that while another copies it.
  #
  # @param count [Integer] of workers
  # @return [Array<String>] the names of those that were made
  def self.create(count, env: ENV)
    all    = Array.new(count) { new(it, env:) }
    server = PG.connect(env.fetch("HTM_DATABASE__URL"))
    there  = server.exec("SELECT datname FROM pg_database").column_values(0)
    (all.map(&:name) - there).each { server.exec("CREATE DATABASE #{server.quote_ident(it)}") }
  ensure
    server&.close
  end

  # @param number [Integer] of the worker, from 0
  # @param env [Hash{String => String}] as config/htm.rb left it for the run
  def initialize(number, env: ENV)
    @number = number
    @env    = env
  end

  # @return [String] such as "htmseek_w2"
  def service = "#{@env.fetch("HTM_SERVICE__NAME").sub(WORKER, "")}_w#{@number}"

  # @return [String] of the database. Only test runs have workers, whatever the environment at hand is
  def name = "#{service}_test"

  # @return [String] the run's, with this database in its place
  def url = @env.fetch("HTM_DATABASE__URL").sub(%r{/[^/?]+(?=\?|\z)}, "/#{name}")

  # @return [Hash{String => String}] what the environment of the worker says instead
  def settings
    given = @env.key?("HTMSEEK_DATABASE_URL") ? { "HTMSEEK_DATABASE_URL" => url } : {} # a process that this one starts would go by it
    { "HTMSEEK_SERVICE_NAME" => service, "HTM_SERVICE__NAME" => service, "HTM_DATABASE__URL" => url, **given }
  end

  # Turns this process to the worker's memory: HTM, its connection, which every model keeps, and
  # the environment, for what the process starts. The connections of the run were closed before
  # the worker was made, so none is shared with it.
  #
  # @param db [Sequel::Database] HTM's
  # @param config [HTM::Config]
  # @return [self]
  def use!(db: HTM.db, config: HTM.config)
    db.disconnect
    @env.update(settings)
    config.service.name = service
    config.database.url = url
    db.opts.update(database: name, uri: url)
    self
  end

  # Puts the fixture into the worker's memory, whatever is in it: a run that was killed in a test that
  # keeps what it writes leaves rows that are not the fixture's, and nobody else has this database.
  # Any other database is left alone.
  #
  # @param fixture [MemoryFixture]
  # @param db [Sequel::Database] HTM's, turned to this memory before
  # @return [self]
  # @raise [Elsewhere]
  def fill!(fixture: MemoryFixture.new, db: HTM.db)
    at = db.get(Sequel.function(:current_database))
    raise Elsewhere, "The database at hand, #{at}, is not #{name}, the memory of worker #{@number}: it was not filled." unless at == name

    fixture.load!(replace: true)
    self
  end
end
