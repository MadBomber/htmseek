# frozen_string_literal: true

module Htmseek
  # HTM opens its database when it is first needed, without a lock. Two
  # threads that need it at the same moment would open two, and HTM's models
  # could then use another one than HTM.db: what they write would be outside
  # of HTM.db's transactions. With this in front of it, the second waits.
  module ConnectOnce
    LOCK = Monitor.new # not a Mutex: loading the models may ask for the database again

    def establish_connection!(...) = LOCK.synchronize { super }
  end
end
