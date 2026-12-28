# frozen_string_literal: true

module Htmseek
  # Data that nobody can change, however deep. A plugin keeps what it gave: a
  # value holds a frozen copy of every String, Array and Hash.
  module Value
    # Like Data.define, with defaults
    #
    #   class Person < Value.define(:name, places: [])
    #
    # @param required [Array<Symbol>] members that must be given
    # @param optional [Hash{Symbol => Object}] the others, with what they are when they are left out
    # @return [Class]
    def self.define(*required, **optional)
      defaults = frozen(optional)
      Data.define(*required, *optional.keys) do
        define_method(:initialize) { |**given| super(**Value.frozen({ **defaults, **given })) }
      end
    end

    # @param thing [Object]
    # @return [Object] a frozen copy of a String, Array or Hash and of all in it; anything else as it is
    def self.frozen(thing)
      case thing
      when String then thing.frozen? ? thing : thing.dup.freeze
      when Array  then thing.map { frozen(it) }.freeze
      when Hash   then thing.to_h { |key, value| [ frozen(key), frozen(value) ] }.freeze
      else thing
      end
    end
  end
end
