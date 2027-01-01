# frozen_string_literal: true

module Htmseek
  module Memory
    # HTM gives the propositions the tags of the memory they were taken from once, and leaves them there
    module Inherited
      module_function

      # Gives the propositions of memories these tags of them as well
      #
      # @param node_ids [Array<Integer>]
      # @param names [Array<String>] of tags that are there
      # @return [void]
      def tag(node_ids, names)
        return if node_ids.empty? || names.empty?

        HTM.db[<<~SQL, HTM::Namespace.home, node_ids, names].insert
          INSERT INTO node_tags (node_id, tag_id, created_at)
          SELECT DISTINCT stated.id, tags.id, now() FROM node_links taken
          JOIN nodes stated ON stated.id = taken.from_node_id AND stated.epistemic_status = 'extracted' AND stated.deleted_at IS NULL
          JOIN node_tags held ON held.node_id = taken.to_node_id AND held.deleted_at IS NULL JOIN tags ON tags.id = held.tag_id AND tags.namespace = ?
          WHERE taken.to_node_id IN ? AND taken.kind = 'derived_from' AND tags.name IN ?
          ON CONFLICT (node_id, tag_id) DO UPDATE SET deleted_at = NULL WHERE node_tags.deleted_at IS NOT NULL
        SQL
      end

      # Takes tags from the propositions of a memory, but for one that has the tag of another memory as well, or that is the text of a document
      #
      # @param node_id [Integer]
      # @param names [Array<String>] of tags
      # @return [Integer] how many links there were
      def untag(node_id, names)
        HTM::TagPropagation.withdraw(node_id, names, except: HTM.db[:htmseek_pieces].select(:node_id))
      end
    end
  end
end
