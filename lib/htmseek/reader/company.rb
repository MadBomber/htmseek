# frozen_string_literal: true

module Htmseek
  class Reader
    # The entities that propositions name, and what they are named with
    class Company
      # @param data [Dataset]
      def initialize(data) = @data = data

      # @param article [Dataset::Article]
      # @return [Array<Hash>] its entities, those its propositions name most first
      def named_in(article)
        named = tally(article.proposition_ids)
        article.entity_ids.map { { **brief(it), propositions: named.fetch(it, 0) } }.sort_by { [ -it[:propositions], it[:name].downcase ] }
      end

      # The entities named in the same sentences as one, by type
      #
      # @param id [Integer] of the entity
      # @param sentences [Hash{Integer => Array<Hash>}] what each names: id:, name:, type:
      # @return [Array<Hash>] type:, entities: and sentences: how many, top: [Hash]
      def self.beside(id, sentences)
        others = sentences.values.flatten(1).reject { it[:id] == id }.tally
        groups = others.group_by { |other, _| other[:type] }.map do |type, found|
          { type:, entities: found.size, sentences: found.sum(&:last), top: most_named(found) }
        end
        groups.sort_by { [ -it[:sentences], it[:type] ] }
      end

      # @param found [Array<Array(Hash, Integer)>] entity and sentences
      # @return [Array<Hash>]
      def self.most_named(found, limit: 4)
        found.max_by(limit) { |other, count| [ count, -other[:id] ] }.map { |other, sentences| { **other, sentences: } }
      end

      # @param ids [Array<Integer>] propositions
      # @return [Hash{Integer => Integer}] how many of them name each entity
      def tally(ids) = ids.flat_map { @data.proposition(it).entity_ids }.tally

      private

      def brief(id) = Briefs.entity(@data.entity(id))
    end
  end
end
