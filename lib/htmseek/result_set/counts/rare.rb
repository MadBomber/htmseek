# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # HTM counts the 1,000 most frequent tags of a level and no more. An open vocabulary may have
      # many more, and who looks for one by its name wants the rare ones too. So the documents that
      # have a tag of that name are found first, and only their tags are counted.
      class Rare
        # @param under [String] the tag above the level
        # @param like [String] a part of the name, in small letters
        def initialize(under, like)
          @under = under
          @like  = like
        end

        # @param query [Query]
        # @return [Query] of those that have such a tag, whatever else it says
        def in(query)
          only = Query::Filter.new(kind: :only, key: "", value: documents.join("-"))
          Query.new(**query.to_h.merge(filters: [ only ], page: 1) { |name, own, more| name == :filters ? own + more : more })
        end

        # @return [Array<Integer>] of the collection the work is within
        def documents
          level = TagPath.depth(@under) + 1
          HTM.db.fetch(<<~SQL, HTM::Namespace.home, @under, level, @like).select_map(:document_id)
            SELECT DISTINCT (nodes.metadata ->> 'document_id')::bigint AS document_id FROM tags
            JOIN node_tags held ON held.tag_id = tags.id AND held.deleted_at IS NULL
            JOIN nodes ON nodes.id = held.node_id AND nodes.deleted_at IS NULL AND jsonb_exists(nodes.metadata, 'document_id')
            WHERE tags.namespace = ? AND tags.deleted_at IS NULL AND starts_with(tags.name, ? || ':')
              AND strpos(translate(split_part(tags.name, ':', ?), '-', ' '), ?) > 0
          SQL
        end
      end
    end
  end
end
