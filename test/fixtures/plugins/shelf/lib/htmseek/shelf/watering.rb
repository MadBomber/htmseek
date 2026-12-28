# frozen_string_literal: true

module Htmseek
  module Shelf
    # Says in which bed a plant stands, in a collection whose domain is garden
    class Watering < Htmseek::Enricher
      BED = Term.new(vocabulary: "beds", code: "B1", name: "North bed")

      def self.about
        EnricherInfo.new(name: "watering", title: "Watering", description: "Which bed a plant stands in, and that it was watered",
                         kinds: %w[shelf], needs_domain: "garden", batch: 2, every: 1)
      end

      def needs?(stored) = !stored.details["watered"]

      def call(stored_list)
        Shelf.reach!
        stored_list.to_h { |stored| [ stored.id, Shelf.dry.include?(stored.key) ? :later : watered ] }
      end

      private

      def watered = Enrichment.new(terms: [ BED ], details: { "watered" => true })
    end
  end
end
