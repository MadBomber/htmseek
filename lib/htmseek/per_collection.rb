# frozen_string_literal: true

module Htmseek
  # Things that are kept one for each collection, made on first use
  #
  # What is called a collection in lib/htmseek is anything with an id, a slug, a
  # namespace, an answers_namespace and a revision, such as a ::Collection.
  class PerCollection
    # @yieldparam collection [#id]
    # @yieldreturn [Object] what is kept for it
    def initialize(&make)
      @make  = make
      @kept  = {}
      @guard = Monitor.new
    end

    # @param collection [#id]
    # @return [Object]
    def [](collection) = @guard.synchronize { @kept[collection.id] ||= @make.call(collection) }

    # Puts something else in the place of what is kept; for tests
    def []=(collection, thing)
      @guard.synchronize { @kept[collection.id] = thing }
    end

    # Makes it again when it is wanted next
    #
    # @param collection [#id]
    # @return [void]
    def forget(collection) = @guard.synchronize { @kept.delete(collection.id) }

    # @return [Array<Object>] all that is kept
    def values = @guard.synchronize { @kept.values }

    # Forgets all of it
    def clear = @guard.synchronize { @kept.clear }
  end

  # Things that are worked out once, each under a name. Who asks for one that is
  # being worked out waits; the others are not held up by it.
  class Once
    # One of them, with a lock of its own
    class Slot
      def initialize
        @guard = Monitor.new
        @found = [] # the value, once there is one; it may be nil
      end

      def value
        @guard.synchronize do
          @found << yield if @found.empty?
          @found.first
        end
      end
    end

    def initialize
      @slots = {}
      @guard = Monitor.new
    end

    # @param name [Symbol]
    # @yieldreturn [Object] what is given from now on
    # @return [Object]
    def keep(name, &) = @guard.synchronize { @slots[name] ||= Slot.new }.value(&)
  end
end
