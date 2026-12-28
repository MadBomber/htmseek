# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # Where each article is on the plane, and how close any two are in meaning.
      # spots: { id => [x, y] }, between 0 and 1. cosines: rows in the order of ids.
      Field = Data.define(:ids, :spots, :cosines, :faithful) do
        def place(id) = ids.bsearch_index { id <=> it }

        # @return [Float] cosine of two articles
        def cosine(one, other) = cosines[place(one)][place(other)]

        # @return [Integer, nil] the article closest in meaning
        def nearest(id, among:) = among.reject { it == id || !spots.key?(it) }.max_by { [ cosine(id, it), -it ] }

        # @return [Float] mean cosine of an article of one and another article of the other
        def mean(ones, others)
          pairs = ones.product(others).reject { |one, other| one == other }
          Layout.mean(pairs.map { cosine(*it) })
        end
      end
    end
  end
end
