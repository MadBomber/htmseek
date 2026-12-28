# frozen_string_literal: true

module Htmseek
  module Memory
    # Notices when the last step of a document was done, and says once that the
    # memory is another now: whoever keeps what they read of it reads all of it again,
    # so that is not said after every step. A step that failed for good is not waited for.
    class Landing
      # For HTM's jobs: looks after each, also after one that failed
      #
      # @param params [Hash] what an HTM job was run with
      # @return [void]
      def self.after_job(params)
        node_ids   = params.values_at("node_id", "node_ids").flatten.compact
        namespace  = HTM.db[:nodes].where(id: node_ids).get(:namespace)
        collection = ::Collection.first(namespace:) or return # the robots' notes
        new(collection).after(node_ids)
      rescue StandardError => e
        HTM.logger.warn "HTMseek: after the step of memory #{node_ids.inspect}: #{e.class}: #{e.message}" # the sweep looks again
      end

      # @param collection [::Collection]
      def initialize(collection)
        @collection = collection
        @waiting    = ::Document.where(collection_id: collection.id, imported_at: nil).live.stored
      end

      # @param node_ids [Array<Integer>] on which something was done
      # @return [Integer] how many documents have nothing more to wait for
      def after(node_ids) = tell(@waiting.where(id: documents_of(node_ids)))

      # @return [Integer] the same for all of the collection
      def all = tell(@waiting)

      private

      # Looks once more under the lock: another job may tell it at the same time, or a new text have come
      def tell(documents) = any_landed?(documents) ? Store.new(@collection).alone { note(landed(documents)) } : 0

      def any_landed?(documents) = !documents.empty? && landed(documents).any?

      def landed(documents) = ::Pipeline.new(@collection).landed(documents)

      # @param ids [Array<Integer>] of documents
      def note(ids)
        count = ::Document.where(id: ids, imported_at: nil).update(imported_at: Time.now)
        @collection.changed! if count.positive?
        count
      end

      # @return [Sequel::Dataset] numbers of the documents with these memories, or those that they were taken from
      def documents_of(node_ids)
        sources = @collection.within { HTM::Models::NodeLink.of_kind(:derived_from).where(from_node_id: node_ids).select_map(:to_node_id) }
        ::Version.where(current: true, id: ::Piece.where(node_id: node_ids | sources).select(:version_id)).select(:document_id)
      end
    end
  end
end
