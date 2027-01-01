# frozen_string_literal: true

require_relative "../free_tags"

module Htmseek
  module Memory
    # Which tags the terms of a document are. A term of a list is the tag that HTM has for it, one of an
    # open vocabulary is made into a tag. Anything else is no tag.
    #
    # The tags made for a document are written down, as they are what has to be taken away one day: by then
    # the vocabulary may have another prefix, or be gone.
    module Filing
      module_function

      # @param document [::Document]
      # @return [Array<String>] names of the tags that it is to have now
      def due(document) = document.terms.then { |terms| headings(terms).map(&:path) | FreeTags.filed(terms).map(&:path) }

      # @param documents [Array<::Document>]
      # @return [Array<String>] names of the tags that they were given
      def given(documents) = headings(documents.flat_map(&:terms)).map(&:path) | HTM.db[:htmseek_filings].where(document_id: documents.map(&:id)).select_map(:path)

      # Writes down which tags a document is given
      #
      # @param document [::Document]
      # @return [void]
      def note(document)
        id, collection_id = document.values.values_at(:id, :collection_id)
        rows  = FreeTags.filed(document.terms).map { [ id, collection_id, it.path, Sequel.pg_array(it.names, :text) ] }
        noted = HTM.db[:htmseek_filings]
        noted.where(document_id: id).delete
        noted.import(%i[document_id collection_id path names], rows)
      end

      # Gives memories these tags, of a tag and one below it the one below, as HTM's NodeTag.link_names does. That asks twice for each
      # name of each memory; this is one statement for all, and writes nothing where they have them already
      #
      # @param node_ids [Array<Integer>] memories that are there
      # @param names [Array<String>] of tags, which need not be there
      # @return [void]
      def link(node_ids, names)
        return if node_ids.empty? || names.empty?

        home = HTM::Namespace.home
        HTM.db[<<~SQL, home, home, node_ids, tags(names)].insert
          INSERT INTO node_tags (node_id, tag_id, created_at)
          SELECT node.id, tag.id, now() FROM nodes node JOIN tags tag ON tag.namespace = ? WHERE node.namespace = ? AND node.id IN ? AND tag.id IN ?
            AND NOT EXISTS (SELECT 1 FROM node_tags held WHERE held.node_id = node.id AND held.tag_id = tag.id AND held.deleted_at IS NULL)
          ON CONFLICT (node_id, tag_id) DO UPDATE SET deleted_at = NULL WHERE node_tags.deleted_at IS NOT NULL
        SQL
      end

      # @param names [Array<String>] of tags
      # @return [Array<Integer>] the most specific of them, made or brought back where they are not there
      def tags(names)
        all   = HTM::Models::Tag
        names = all.most_specific(names)
        there = all.where(name: names).select_hash(:name, :id)
        names.map { |name| there[name] || all.find_or_create_by_name(name).id }
      end

      # @param terms [Array<Hash>] "vocabulary" and "code" of each
      # @return [Array<HTM::Models::VocabularyTerm>] those of lists that HTM has
      def headings(terms) = terms.map { it.values_at("code", "vocabulary") }.filter_map { |code, list| HTM::TagVocabulary.heading(code, list) unless FreeTags.vocabulary(list) }
    end
  end
end
