# Which of two equal things sort_by puts first is up to the C library, so it is
# another one on Linux than on macOS. While recordings are made and compared,
# equal things stay in the order they were in.
module StableSorting
  @on = false

  class << self
    attr_accessor :on

    def during
      @on = true
      yield
    ensure
      @on = false
    end
  end

  # Goes in front of Array, Hash and the other collections
  module Ties
    def sort_by(&block)
      return super unless block && StableSorting.on

      each_with_index.map { |item, at| [ block.call(item), at, item ] }.sort { |one, other| (one[0] <=> other[0]).then { it&.zero? ? one[1] <=> other[1] : it } }.map(&:last)
    end

    def max_by(count = nil, &block)
      return super unless block && count && StableSorting.on

      each_with_index.map { |item, at| [ block.call(item), at, item ] }.sort { |one, other| (other[0] <=> one[0]).then { it&.zero? ? one[1] <=> other[1] : it } }.first(count).map(&:last)
    end
  end
end

[ Enumerable, Array, Hash, Set, Range, Enumerator ].each { it.prepend(StableSorting::Ties) }
