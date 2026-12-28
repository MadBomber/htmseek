# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # Puts alike items side by side: joins the two most alike chains at their
      # most alike ends until one is left. Every method takes a block that says
      # how alike two items are.
      module Chains
        module_function

        # @yieldparam pair [Object] two items
        # @return [Array] the items in their order
        def seriate(items, &alike)
          chains = items.map { [ it ] }
          while chains.size > 1
            pair   = closest(chains, &alike)
            chains = chains.reject { |chain| pair.any? { it.equal?(chain) } } << join(*pair, &alike)
          end
          chains.first.to_a
        end

        # @return [Array(Array, Array)] the two chains whose items are most alike on average
        def closest(chains, &alike) = chains.combination(2).max_by { |one, other| likeness(one, other, &alike) }

        # @return [Float]
        def likeness(one, other) = one.product(other).sum { yield(*it) }.fdiv(one.size * other.size)

        # @return [Array] both chains as one, each perhaps turned round
        def join(one, other)
          ways = [ one, one.reverse ].product([ other, other.reverse ])
          ways.max_by { |left, right| yield(left.last, right.first) }.flatten(1)
        end
      end
    end
  end
end
