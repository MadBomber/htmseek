# frozen_string_literal: true

require_relative "draft"

module Htmseek
  module Memory
    # Puts the documents of a collection into its memory, and takes them out.
    # Everything here can be done again: what was done already is left as it is.
    #
    # HTM keeps equal texts of a namespace as one memory, so a memory may belong
    # to several documents. Whose it is, is only in the table of pieces.
    #
    # The models take a minute to read a document, and others go on meanwhile. So
    # each change looks at how things are when it is made, one change at a time.
    class Store
      # @param collection [::Collection]
      def initialize(collection)
        @collection = collection
      end

      # Makes a version the one that is remembered. The new memories come before
      # the old ones go: when it breaks off, the old text can still be found.
      # A document that is forgotten by then has its version, but no memory.
      #
      # @param document [::Document]
      # @param version [::Version] of the document
      # @return [Array<Integer>] its memories, in order
      def store(document, version)
        @collection.within do
          remember(document, version)
          switch(document, version)
          nodes_of(::Version.where(id: version.id))
        end
      rescue StandardError
        clear_forgotten(document)
        raise
      end

      # Takes a document out of the memory. Its text and its place in the sources stay.
      #
      # @param document [::Document]
      # @param by [String] an email, or "source:<id>"
      # @return [void]
      def forget(document, by:)
        change do
          document.update(forgotten_at: Time.now, forgotten_by: by)
          forget_unused_of(document)
        end
      end

      # Takes back .forget
      #
      # @param document [::Document]
      # @return [void]
      def restore(document)
        change do
          document.update(forgotten_at: nil, forgotten_by: nil)
          revive(document.versions_dataset.where(current: true))
        end
      end

      # Forgets what came into the memory after its document was forgotten: the
      # import that brought it broke off
      #
      # @param document [::Document]
      # @return [void]
      def clear_forgotten(document)
        change { forget_unused_of(document) } unless document.this.exclude(forgotten_at: nil).empty?
      end

      # Removes documents for good, with their texts and their memories
      #
      # @param documents [Sequel::Dataset] of the collection
      # @return [void]
      def discard(documents)
        change do
          ids   = documents.select_map(:id)
          nodes = nodes_of(::Version.where(document_id: ids))
          ::Document.where(id: ids).delete
          forget_unused(nodes)
        end
      end

      private

      def remember(document, version)
        draft = Draft.new(document, version)
        memory(draft.reader) { draft.put_into(it) }
      end

      # The document is read again: somebody may have forgotten it meanwhile
      def switch(document, version)
        change do
          document.lock!
          version.current!
          revive(::Version.where(id: version.id)) unless document.forgotten?
          forget_unused_of(document)
        end
      end

      # In one transaction, and whoever keeps what they read reads again. HTM's
      # lock comes first, as everywhere: no other change goes on at the same time.
      def change(&)
        @collection.within do
          HTM.db.transaction do
            HTM::NodeMerge.lock
            yield
            @collection.changed!
          end
        end
      end

      # Brings back the memories of versions that were forgotten. HTM has one
      # memory for a text; when another has the text now, the piece gets that one.
      # What a caretaker has merged or replaced stays so.
      #
      # @param versions [Sequel::Dataset]
      def revive(versions)
        pieces    = ::Piece.where(version_id: versions.select(:id))
        gone      = HTM::Models::Node.deleted.where(id: pieces.select(:node_id))
        forgotten = gone.unretired.select_map(:id)
        now       = HTM::Models::Node.where(content_hash: gone.select(:content_hash)).as_hash(:content_hash, :id)
        gone.select_map(%i[id content_hash]).each do |node_id, text|
          if now.key?(text) then pieces.where(node_id:).update(node_id: now[text])
          elsif forgotten.include?(node_id) then memory { it.restore(node_id) }
          end
        end
      end

      # Forgets what a document has or had in the memory, and does not need
      def forget_unused_of(document) = forget_unused(nodes_of(document.versions_dataset), of: document.id)

      # Forgets those that are there and that nobody needs
      #
      # @param node_ids [Array<Integer>]
      # @param of [Integer, nil] the document whose they were
      def forget_unused(node_ids, of: nil)
        unused = node_ids - ::Piece.where(node_id: node_ids, version_id: needed(of).select(:id)).select_map(:node_id)
        there  = HTM::Models::Node.where(id: unused).select_map(:id)
        memory { |htm| there.each { htm.forget(it) } }
      end

      # The current versions of all live documents, and every version of those that
      # are being imported now, as one of them will be the current one
      #
      # @param document_id [Integer, nil] of this one, the current version only
      # @return [Sequel::Dataset]
      def needed(document_id)
        live      = ::Document.live
        importing = live.importing.exclude(id: document_id || 0)
        ::Version.where(current: true, document_id: live.select(:id)).or(document_id: importing.select(:id))
      end

      # @param versions [Sequel::Dataset]
      # @return [Array<Integer>] their memories
      def nodes_of(versions) = ::Piece.where(version_id: versions.select(:id)).order(:position).select_map(:node_id).uniq

      def memory(robot = READER, &) = Memory.with(robot, namespace: @collection.namespace, &)
    end
  end
end
