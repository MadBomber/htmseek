require "fileutils"
require "pg"

# One test run at a time for what runs share. Each empties the tables and fills them again
# as it begins, and brings the collection in line with its own plugins: another run that is
# under way then finds other rows than it wrote, or none, or "database is locked". It fails
# in tests that have nothing to do with it, and passes the next time.
#
# Neither lock is left behind: PostgreSQL and the operating system let go of them when the
# process ends, however that is.
#
# The workers of a parallel run are copies of the process that has the locks, and have them
# with it: the run is over when the last of them is gone. They do not ask for them again.
class OneRun
  class Taken < StandardError; end

  # Both are held until the process ends. One that nobody refers to would be closed by the garbage collector
  #
  # @param url [String] of HTM's database
  # @param checkout [Pathname]
  # @return [Array<Database, Checkout>]
  # @raise [Taken] when another run has one of them
  def self.claim!(url, checkout:) = @held = [ Checkout.new(checkout.join("tmp/test_run.lock")), Database.new(url) ].each(&:claim!)

  # For a worker, as it begins: it keeps what it has of the run's locks until it ends, and its end
  # does not take them from the run.
  #
  # @return [void]
  def self.shared! = @held&.each(&:shared!)

  # Holds the locks for as long as the block takes, and lets go of them
  #
  # @param locks [Array<Database, Checkout>]
  # @raise [Taken] when a test run has one of them
  def self.alone(*locks)
    held = []
    locks.each { held << it.tap(&:claim!) }
    yield
  ensure
    held.each(&:release)
  end

  # For a rake task that changes what a test run reads: it is done alone, or the task ends with a sentence
  #
  # @param lock [Database, Checkout]
  # @param hint [String, nil] what else can be done about it
  def self.task(lock, hint: nil, &)
    alone(lock, &)
  rescue Taken => e
    abort [ "#{e.message}\nNothing was changed.", hint ].compact.join(" ")
  end

  # @param what [String] that is shared
  # @param who [String, nil] the number of the other process
  def self.refuse(what, who)
    raise Taken, "Another test run (process #{who || "unknown"}) uses #{what}. Two would spoil each other's rows, so this one did not begin. " \
                 "Wait for it, or work in a worktree of your own with an HTMSEEK_SERVICE_NAME of its own."
  end

  # HTM's database, whatever checkout it is used from: an advisory lock, on a connection of its own
  class Database
    KEY  = 4_867_736_335 # any number, the same for all
    NAME = "htmseek tests, process "

    def initialize(url) = @url = url

    def claim!
      @connection = PG.connect(@url, application_name: "#{NAME}#{Process.pid}")
      return if @connection.exec("SELECT pg_try_advisory_lock(#{KEY})").getvalue(0, 0) == "t"

      name, other = @connection.db, holder
      release
      OneRun.refuse("the database #{name}", other)
    end

    def release = @connection.close

    # A process says goodbye to PostgreSQL as it ends, on every connection it knows, and this one
    # is the run's. So the worker's copy says it to nobody, and the line itself stays open under
    # another number for as long as the worker lives.
    #
    # The number stays the connection's alone to close. IO#reopen with a mode forgets that it was told so,
    # and Ruby would close it when it tidies up: by then it is the number of whatever was opened since.
    #
    # @return [IO] the line
    def shared!
      line  = IO.for_fd(@connection.socket, autoclose: false)
      @line = line.dup
      line.reopen(File::NULL, "r+")
      line.autoclose = false
      @line
    end

    private
      # @return [String, nil]
      def holder
        @connection.exec(<<~SQL).values.dig(0, 0)&.delete_prefix(NAME)
          SELECT application_name FROM pg_stat_activity JOIN pg_locks USING (pid)
          WHERE locktype = 'advisory' AND granted AND database = (SELECT oid FROM pg_database WHERE datname = current_database())
            AND (classid::bigint << 32) + objid::bigint = #{KEY}
        SQL
      end
  end

  # The SQLite files of the checkout, which are the same whatever HTMSEEK_SERVICE_NAME says, so PostgreSQL
  # cannot tell. The file stays, the lock on it does not
  class Checkout
    def initialize(path) = @path = path.to_s

    def claim!
      FileUtils.mkdir_p(File.dirname(@path))
      @file = File.open(@path, File::RDWR | File::CREAT)
      OneRun.refuse("this checkout", @file.read.presence) unless @file.flock(File::LOCK_EX | File::LOCK_NB)

      @file.truncate(0)
      @file.write(Process.pid)
      @file.flush
    end

    def release = @file.close

    # The operating system keeps the lock for as long as one copy of the process has the file open
    def shared! = nil
  end
end
