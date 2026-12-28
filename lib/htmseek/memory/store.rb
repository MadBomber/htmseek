# frozen_string_literal: true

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

      # @param document [::Document]
      # @param text [String]
      # @return [Array<String>] what is remembered, each a memory of its own; the first begins with the title
      def cut(document, text)
        title = document.title
        whole = text == title || text.start_with?("#{title}\n") ? text : "#{title}\n\n#{text}"
        whole.size <= Settings.get("core", "whole_up_to") ? [ whole ] : HTM::Loaders::MarkdownChunker.new.chunk(whole)
      end

      # @param document [::Document]
      # @param piece [Integer] its position
      # @return [Hash] what HTM keeps beside the text: the facets, and what the core adds
      def metadata(document, piece)
        { **legacy(document), **document.facets, "document_id" => document.id, "piece" => piece, "kind" => document.kind, "source_ids" => document.source_ids }
      end

      private

      # What Dataset, the drawer and the searches read of an article until step
      # 2.4 has them read the document
      def legacy(document)
        people = document.people
        { "source" => document.kind, "title" => document.title, "url" => document.address, "authors" => people.map { it["name"] } }.compact
      end

      # The memory of each piece is noted at once, before the slow part, so that
      # a second try goes on where the first one stopped
      def remember(document, version)
        known = version.pieces_dataset.select_map(:position)
        cut(document, version.text).each_with_index do |text, position|
          next if known.include?(position)

          memory(reader_of(document)) do |htm|
            htm.remember(text, metadata: metadata(document, position), tags: tags(document), occurred_at: document.date&.iso8601) do |node_id|
              ::Piece.create(version_id: version.id, node_id:, position:)
            end
          end
        end
      end

      def switch(version)
        HTM.db.transaction do
          ::Version.where(document_id: version.document_id, current: true).exclude(id: version.id).update(current: false)
          version.update(current: true)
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

      # @return [Array<String>] the tags of the document's terms, of vocabularies that HTM has
      def tags(document)
        terms = document.details["terms"].to_a.map { it.values_at("code", "vocabulary") }
        terms.filter_map { |code, vocabulary| HTM::TagVocabulary.heading(code, vocabulary)&.path }
      end

      # @return [String] the robot that reads such documents, known by the kind of source
      def reader_of(document) = "#{Htmseek.registry.source(document.kind)&.about&.title || "Document"} Reader"

      def memory(robot = READER, &) = Memory.with(robot, namespace: @collection.namespace, &)
    end
  end
end
