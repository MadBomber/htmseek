# Lets the threads that a test starts see what it wrote, which is taken back afterwards:
# they use its connection to HTM's database, one after the other.
#
#   on_one_connection { office.ask("What eats hostas?") { reach }.follow { } }
module OneConnection
  # @yield while every thread has the connection of this one
  def on_one_connection
    pool, turn = HTM.db.pool, Monitor.new
    HTM.db.synchronize do |connection|
      pool.define_singleton_method(:hold) { |_server = nil, &work| turn.synchronize { work.call(connection) } }
      yield
    ensure
      pool.singleton_class.remove_method(:hold)
    end
  end
end
