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

    # @return [Array<Object>] all that is kept
    def values = @guard.synchronize { @kept.values }

    # Forgets all of it
    def clear = @guard.synchronize { @kept.clear }
  end

  # Things that are worked out once, each under a name
  class Once
    def initialize
      @kept  = {}
      @guard = Monitor.new
    end

    # @param name [Symbol]
    # @yieldreturn [Object] what is given from now on
    # @return [Object]
    def keep(name) = @guard.synchronize { @kept[name] ||= yield }
  end
end
