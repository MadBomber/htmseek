# Watches that whoever takes HTM's lock has no document locked yet. Two that take
# them the other way round wait for each other.
#
# Only for tests that are not taken back: within one long transaction every lock
# of the setup is still held.
module LockOrder
  LOCKED = <<~SQL.freeze
    SELECT mode FROM pg_locks WHERE pid = pg_backend_pid() AND relation = 'htmseek_documents'::regclass AND mode IN ('RowShareLock', 'RowExclusiveLock')
  SQL
  HELD = "SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND locktype = 'advisory'".freeze

  # @return [Integer] how often HTM's lock was taken first
  # @raise [Minitest::Assertion]
  def watching_locks(&)
    lock  = HTM::NodeMerge.method(:lock)
    taken = 0
    first = lambda do
      if HTM.db.get(Sequel.lit("(#{HELD})")).zero?
        assert_empty HTM.db.fetch(LOCKED).map(:mode), "a document was locked before HTM's lock"
        taken += 1
      end
      lock.call
    end
    HTM::NodeMerge.stub(:lock, first, &)
    taken
  end
end
