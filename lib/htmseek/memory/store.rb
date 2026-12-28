# frozen_string_literal: true

require_relative "draft"
require_relative "annotation"
require_relative "revival"
require_relative "revising"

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
      include Revising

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
          remember(Draft.new(document, version))
          switch(document, version)
          nodes_of(::Version.where(id: version.id))
        end
      rescue StandardError
        clear_forgotten(document)
        raise
      end

      # Takes a document out of the memory. Its text and its place in the sources
      # stay. What a person forgot is not forgotten again by a source.
      #
      # @param document [::Document]
      # @param by [String] an email, or "source:<id>"
      # @return [void]
      def forget(document, by:)
        change do
          forget_unused_of(document) if document.give_up(by)
        end
      end

      # Takes back .forget
      #
      # @param document [::Document]
      # @param by [String] an email, or "source:<id>", which cannot bring back what a person forgot
      # @return [void]
      def restore(document, by: "")
        change do
          next unless document.take_back(by)

          revive(document.versions_dataset.where(current: true))
          Annotation.new(document).call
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

      # Does the block as one change of the memory: in one transaction, and
      # whoever keeps what they read of it reads again. HTM's lock comes first, as
      # everywhere: no other change goes on at the same time.
      #
      # @return [Object] of the block
      def change = alone { yield.tap { @collection.changed! } }

      # The same for what nobody reads yet, or that is not in the memory. Whoever
      # writes to several documents, or to their listings and enrichments, which
      # locks the documents as well, does so in here: the documents may be locked
      # only after HTM's lock, else two of them wait for each other.
      #
      # @return [Object] of the block
      def alone
        @collection.within do
          HTM.db.transaction do
            HTM::NodeMerge.lock
            yield
          end
        end
      end

      private

      def remember(draft) = memory(draft.reader) { draft.put_into(it) }

      # The document is read again: somebody may have forgotten it meanwhile
      def switch(document, version)
        change do
          document.lock!
          is_new = !version.refresh.current?
          version.current!
          revive(::Version.where(id: version.id)) unless document.forgotten?
          forget_unused_of(document)
          document.another_text! if is_new
          Annotation.new(document).call
        end
      end

      # @param versions [Sequel::Dataset]
      def revive(versions) = memory { Revival.new(versions).call(it) }

      # Forgets what a document has or had in the memory, and does not need
      def forget_unused_of(document) = forget_unused(nodes_of(document.versions_dataset), but: document.id)

      # Forgets those that are there and that nobody needs
      #
      # @param node_ids [Array<Integer>]
      # @param but [Integer] see #needed
      def forget_unused(node_ids, but: 0)
        unused = node_ids - ::Piece.where(node_id: node_ids, version_id: needed(but).select(:id)).select_map(:node_id)
        there  = HTM::Models::Node.where(id: unused).select_map(:id)
        memory { |htm| there.each { htm.forget(it) } }
      end

      # The current versions of all live documents, and every version of those that
      # are being imported now, as one of them will be the current one
      #
      # @param but [Integer] of this document, the current version only
      # @return [Sequel::Dataset]
      def needed(but)
        live      = ::Document.live
        importing = live.importing.exclude(id: but)
        ::Version.where(current: true, document_id: live.select(:id)).or(document_id: importing.select(:id))
      end

      # @param versions [Sequel::Dataset]
      # @return [Array<Integer>] their memories
      def nodes_of(versions) = ::Piece.where(version_id: versions.select(:id)).order(:position).select_map(:node_id).uniq

      def memory(robot = READER, &) = Memory.with(robot, namespace: @collection.namespace, &)
    end
  end
end
