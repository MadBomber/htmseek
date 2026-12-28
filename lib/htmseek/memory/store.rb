# frozen_string_literal: true

require_relative "draft"

module Htmseek
  module Memory
    # Puts the documents of a collection into its memory, and takes them out.
    # Everything here can be done again: what was done already is left as it is.
    #
    # HTM keeps equal texts of a namespace as one memory, so a memory may belong
    # to several documents. Whose it is, is only in the table of pieces.
    class Store
      # @param collection [::Collection]
      def initialize(collection)
        @collection = collection
      end

      # Makes a version the one that is remembered. The new memories come before
      # the old ones go: when it breaks off, the old text can still be found.
      #
      # @param document [::Document]
      # @param version [::Version] of the document
      # @return [Array<Integer>] its memories, in order
      def store(document, version)
        @collection.within do
          remember(document, version)
          switch(version)
          forget_unused(nodes_of(::Version.where(document_id: document.id, current: false)))
          nodes_of(::Version.where(id: version.id))
        end
      end

      # Takes a document out of the memory. Its text and its place in the sources stay.
      #
      # @param document [::Document]
      # @param by [String] an email, or "source:<id>"
      # @return [void]
      def forget(document, by:)
        change do
          document.update(forgotten_at: Time.now, forgotten_by: by)
          forget_unused(document.node_ids)
        end
      end

      # Takes back .forget
      #
      # @param document [::Document]
      # @return [void]
      def restore(document)
        change do
          document.update(forgotten_at: nil, forgotten_by: nil)
          forgotten = HTM::Models::Node.deleted.where(id: document.node_ids).select_map(:id)
          memory { |htm| forgotten.each { htm.restore(it) } }
        end
      end

      private

      # The memory of each piece is noted at once, before the slow part, so that
      # a second try goes on where the first one stopped
      def remember(document, version)
        known = version.pieces_dataset.select_map(:position)
        draft = Draft.new(document)
        draft.cut(version.text).each_with_index { |text, position| remember_piece(text, position, draft, version) unless known.include?(position) }
      end

      def remember_piece(text, position, draft, version)
        memory(draft.reader) do |htm|
          htm.remember(text, **draft.beside(position)) { |node_id| ::Piece.create(version_id: version.id, node_id:, position:) }
        end
      end

      def switch(version)
        HTM.db.transaction do
          version.current!
          @collection.changed!
        end
      end

      # In one transaction, and whoever keeps what they read reads again
      def change(&)
        @collection.within do
          HTM.db.transaction do
            yield
            @collection.changed!
          end
        end
      end

      # Forgets those that are there and that no current text of a live document has
      #
      # @param node_ids [Array<Integer>]
      def forget_unused(node_ids)
        live   = ::Version.where(current: true, document_id: ::Document.live.select(:id))
        unused = node_ids - ::Piece.where(node_id: node_ids, version_id: live.select(:id)).select_map(:node_id)
        there  = HTM::Models::Node.where(id: unused).select_map(:id)
        memory { |htm| there.each { htm.forget(it) } }
      end

      # @param versions [Sequel::Dataset]
      # @return [Array<Integer>] their memories
      def nodes_of(versions) = ::Piece.where(version_id: versions.select(:id)).order(:position).select_map(:node_id).uniq

      def memory(robot = READER, &) = Memory.with(robot, namespace: @collection.namespace, &)
    end
  end
end
