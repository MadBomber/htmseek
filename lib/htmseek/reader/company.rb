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
      # @param entity [Dataset::Entity]
      # @return [Array<Hash>] type:, entities: and sentences: how many, top: [Hash]
      def goes_with(entity)
        together = tally(entity.proposition_ids).except(entity.id).group_by { |id, _| @data.entity(id).type }
        together.map { |type, found| { type:, entities: found.size, sentences: found.sum(&:last), top: most_named(found) } }.sort_by { -it[:sentences] }
      end

      # @param ids [Array<Integer>] propositions
      # @return [Hash{Integer => Integer}] how many of them name each entity
      def tally(ids) = ids.flat_map { @data.proposition(it).entity_ids }.tally

      # @param found [Array<Array(Integer, Integer)>] entity and sentences
      # @return [Array<Hash>]
      def most_named(found, limit: 4)
        found.max_by(limit) { |id, count| [ count, -id ] }.map { |id, sentences| { **brief(id), sentences: } }
      end

      private

      def brief(id) = Briefs.entity(@data.entity(id))
    end
  end
end
