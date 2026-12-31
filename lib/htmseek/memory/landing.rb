# frozen_string_literal: true

module Htmseek
  module Memory
    # Notices when the last step of a document was done, and says once that the
    # memory is another now: whoever keeps what they read of it reads all of it again,
    # so that is not said after every step. A step that failed for good is not waited for.
    class Landing
      # For HTM's jobs, see Steps.look_after
      #
      # @param node_ids [Array<Integer>] that an HTM job was run for
      # @return [void]
      def self.after_job(node_ids) = of(node_ids)&.after(node_ids)

      # @param node_ids [Array<Integer>] of one namespace
      # @return [Landing, nil] of their collection; the robots' notes are in none
      def self.of(node_ids)
        namespace = HTM.db[:nodes].where(id: node_ids).get(:namespace)
        ::Collection.first(namespace:)&.then { new(it) }
      end

      # @param collection [::Collection]
      def initialize(collection)
        @collection = collection
        @documents  = ::Document.where(collection_id: collection.id)
        @waiting    = @documents.where(imported_at: nil).live.stored
      end

      # Something is to be done on documents that may have come to their end: that is told anew. Which
      # have, is seen under the lock only: a job may be writing it down at this moment.
      #
      # @param node_ids [Array<Integer>]
      # @return [void]
      def await(node_ids)
        ended = @documents.where(id: documents_of(node_ids)).exclude(imported_at: nil)
        Store.new(@collection).alone { ended.update(imported_at: nil) }
      end

      # @param node_ids [Array<Integer>] on which something was done
      # @return [Integer] how many documents have nothing more to wait for
      def after(node_ids) = tell(@waiting.where(id: documents_of(node_ids)))

      # @param documents [Sequel::Dataset] of the collection
      # @return [Integer] the same, whatever was done on them
      def all(documents = @documents) = tell(@waiting.where(id: documents.select(:id)))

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
