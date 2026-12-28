# frozen_string_literal: true

module Htmseek
  module Memory
    # What earlier versions left on the memories of a collection. They took a term from
    # a memory by marking the link as deleted, and HTM brings all links back when a memory
    # is restored. HTM itself marks links only together with their memory, at the same time:
    # one with another time was marked by HTMseek, for a term that a document had lost.
    class Leftovers
      # Looks after each collection, and says what was done
      #
      # @return [Array<String>] sentences
      def self.told = ::Collection.order(:id).all.flat_map { new(it).told }

      # @param collection [::Collection]
      def initialize(collection) = @collection = collection

      # @return [Array<String>]
      def told
        gone    = orphans # before some of them are given to others
        settled = Settling.new(@collection).call
        said    = [ "#{delete_terms} links to terms that a document had lost were deleted, #{gone} forgotten memories name a document that was removed." ]
        said.unshift("#{settled} memories were brought in line with their documents.") if settled.positive?
        said.map { "#{@collection.name}: #{it}" }
      end

      # Memories that may still have the terms of a document that is gone: whose they were is not known any more.
      # The terms come back with the memory if its text is imported again.
      #
      # @return [Integer]
      def orphans
        named = Sequel.lit("(metadata ->> 'document_id')::bigint")
        nodes.exclude(deleted_at: nil).exclude(named => nil).exclude(named => ::Document.select(:id)).count
      end

      # @return [Integer] how many links there were
      def delete_terms
        ours = Sequel.pg_array(Htmseek.registry.vocabularies.map(&:name), :text)
        Store.new(@collection).alone { HTM.db.fetch(<<~SQL, @collection.namespace, ours).all.size }
          DELETE FROM node_tags link USING nodes, tags
          WHERE nodes.id = link.node_id AND tags.id = link.tag_id AND nodes.namespace = ? AND link.deleted_at IS NOT NULL
            AND link.deleted_at IS DISTINCT FROM nodes.deleted_at AND tags.name IN (SELECT path FROM vocabulary_terms WHERE vocabulary = ANY (?))
          RETURNING link.id
        SQL
      end

      private

      def nodes = HTM.db[:nodes].where(namespace: @collection.namespace)
    end
  end
end
