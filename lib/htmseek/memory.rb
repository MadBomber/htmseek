# frozen_string_literal: true

require_relative "memory/store"

module Htmseek
  # The HTM instances the application uses. An instance has working memory,
  # which is not made for several threads, so each is used under a lock.
  module Memory
    READER = "Atlas Reader"
    KEEPER = "Atlas Keeper" # forgets and restores for the store, which must not wait for somebody who reads

    @instances = {}
    @stale     = {} # those that have to forget their recalls before they are used again
    @locks     = Hash.new { |hash, name| hash[name] = Monitor.new }
    @guard     = Monitor.new

    module_function

    # @param robot_name [String] starts with "Atlas", which keeps it out of the graph
    # @param namespace [String, nil] nil: that of the collection the work is within
    # @yieldparam htm [HTM]
    # @return [Object] the block's value
    #
    # @example
    #   Htmseek::Memory.with { |htm| htm.recall('leukemia', strategy: :hybrid, raw: true) }
    def with(robot_name = READER, namespace: nil)
      namespace ||= HTM::Namespace.home
      key  = [ robot_name, namespace ]
      lock = @guard.synchronize { @locks[key] }
      lock.synchronize { yield(fresh(key) { @instances[key] ||= HTM.new(robot_name:, namespace:) }) }
    end

    # @param key [Array(String, String)] robot and namespace; its lock is held
    # @yieldreturn [HTM]
    # @return [HTM] without recalls from before the last change
    def fresh(key)
      stale = @guard.synchronize { @stale.delete(key) }
      yield.tap { it.long_term_memory.clear_cache! if stale }
    end

    # Forgets every instance: each has a robot in the database, and that is gone
    # when a test takes back what it wrote
    def reset! = @guard.synchronize { [ @instances, @stale ].each(&:clear) }

    # Makes every instance search again. Each keeps the results of its recalls
    # for some minutes and does not notice what another one changed. It is done when
    # the instance is used next, so that nobody waits for one that is busy.
    #
    # @return [void]
    def forget_recalls
      @guard.synchronize { @instances.each_key { @stale[it] = true } }
    end
  end
end
