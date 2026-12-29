require "pg"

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
  def self.files(root = Rails.root) = Dir.glob("storage/*.sqlite3_[0-9]*", base: root.to_s).sort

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

  # For the rake task: what is there, and what became of it
  #
  # @param drop [Boolean] takes them away
  # @return [String] what to tell
  def self.task(drop: false, env: ENV, root: Rails.root)
    service = env.fetch("HTM_SERVICE__NAME")
    server  = PG.connect(env.fetch("HTM_DATABASE__URL"))
    names, files = left(server, service, env.fetch("HTM_ENV")), files(root)
    return "No worker of #{service} has left a database or a file." if names.empty? && files.empty?
    return [ *names, *files, "DROP=1 removes them. They are kept for the next parallel run otherwise." ].join("\n") unless drop

    [ *drop(server, names), *files.each { File.delete(File.join(root, it)) }.map { "deleted #{it}" } ].join("\n")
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

  # @return [String] of the database
  def name = "#{service}_#{@env.fetch("HTM_ENV")}"

  # @return [String] the run's, with this database in its place
  def url = @env.fetch("HTM_DATABASE__URL").sub(%r{/[^/?]+(?=\?|\z)}, "/#{name}")

  # @return [Hash{String => String}] what the environment of the worker says instead
  def settings = { "HTMSEEK_SERVICE_NAME" => service, "HTM_SERVICE__NAME" => service, "HTM_DATABASE__URL" => url }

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
end
