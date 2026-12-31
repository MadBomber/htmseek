# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Hits
      # What is named in the documents of a page, and what they are filed under. Those
      # in the most documents of the page come first: they are what these have to do with one another.
      class Marks
        MOST = 6 # of a document

        # What makes a Mark of a row
        NAME = ->(row) { Mark.of(row[:name], row[:type], kind: :name, key: row[:type], value: row[:name]) }
        TERM = ->(row) { Mark.of(row[:label], row[:vocabulary], kind: :term, key: "", value: row[:name]) }

        # @param pieces [Hash{Integer => Array<Integer>}] the memories of each document
        # @param chosen [Array<Query::Filter>] what all of them have, which is not said again
        def initialize(pieces, chosen: [])
          @pieces = pieces
          @chosen = chosen.map(&:to_s)
        end

        # @return [Hash{Integer => Array<Mark>}] by document
        def to_h
          often = marks.values.flatten.tally
          marks.transform_values { |list| list.sort_by.with_index { |mark, at| [ -often.fetch(mark), at ] }.first(MOST) }
        end

        private

        # @return [Hash{Integer => Array<Mark>}] all of each document, its names first
        def marks
          @marks ||= begin
            names, terms = named, filed
            @pieces.transform_values { |nodes| made(NAME, names, nodes) + made(TERM, terms, nodes) }
          end
        end

        def made(maker, rows, nodes) = rows.values_at(*nodes).compact.flatten(1).filter_map(&maker).uniq.reject { @chosen.include?(it.filter) }

        def nodes = @pieces.values.flatten

        # @return [Hash{Integer => Array<Hash>}] the entities of each memory
        def named = HTM::EntityLookup.by_node(nodes)

        # @return [Hash{Integer => Array<Hash>}] the tags of each memory that are terms of a vocabulary: those of a list,
        #   and those that came with the documents, called what is written there
        def filed
          rows = HTM.db.fetch(<<~SQL, nodes, HTM::Namespace.home, FreeTags.among(Sequel[:tags][:name])).all
            SELECT held.node_id, tags.name, term.label, term.vocabulary FROM node_tags held
            JOIN tags ON tags.id = held.tag_id LEFT JOIN vocabulary_terms term ON term.id = tags.vocabulary_term_id
            WHERE held.node_id IN ? AND tags.namespace = ? AND held.deleted_at IS NULL AND tags.deleted_at IS NULL AND (term.id IS NOT NULL OR ?)
            ORDER BY held.node_id, tags.name
          SQL
          FreeTags.named(rows).map { |row| row[:names]&.then { { **row, label: it.last } } || row }.group_by { it[:node_id] }
        end
      end
    end
  end
end
