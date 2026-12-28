# frozen_string_literal: true

module Htmseek
  module Memory
    # A document as HTM is given it: cut into pieces, with what goes beside each
    class Draft
      # @param document [::Document]
      # @param version [::Version] whose text it is
      def initialize(document, version)
        @document = document
        @version  = version
      end

      # The memory of each piece is noted at once, before the slow part, so that
      # a second try goes on where the first one stopped. A piece whose memory was
      # forgotten meanwhile is not done.
      #
      # @param htm [HTM]
      # @return [void]
      def put_into(htm)
        known = @version.pieces_dataset.where(node_id: HTM::Models::Node.select(:id)).select_map(:position)
        cut.each_with_index { |text, position| put(htm, text, position) unless known.include?(position) }
      end

      # @return [Array<String>] what is remembered, each a memory of its own; the first begins with the title
      def cut = whole.size <= Settings.get("core", "whole_up_to") ? [ whole ] : HTM::Loaders::MarkdownChunker.new.chunk(whole)

      # @return [String] title and text
      def whole
        title, text = @document.title, @version.text
        text == title || text.start_with?("#{title}\n") ? text : "#{title}\n\n#{text}"
      end

      # @param piece [Integer] its position
      # @return [Hash] what HTM keeps beside the text: the facets, and what the core adds
      def metadata(piece)
        { **legacy, **@document.facets, "document_id" => @document.id, "piece" => piece, "kind" => @document.kind, "source_ids" => @document.source_ids }
      end

      # What Dataset, the drawer and the searches read of an article until step
      # 2.4 has them read the document
      def legacy
        people = @document.people
        places = people.to_h { it.values_at("name", "places") }.reject { |_, own| own.blank? }
        { "source" => @document.kind, "title" => @document.title, "url" => @document.address, "authors" => people.map { it["name"] },
          "affiliations" => places.presence }.compact
      end

      # @return [Array<String>] the tags of the document's terms, of vocabularies that HTM has
      def tags
        terms = @document.terms.map { it.values_at("code", "vocabulary") }
        terms.filter_map { |code, vocabulary| HTM::TagVocabulary.heading(code, vocabulary)&.path }
      end

      # @return [String] the robot that reads such documents, known by the kind of source
      def reader = "#{Htmseek.registry.source(@document.kind)&.about&.title || "Document"} Reader"

      private

      def put(htm, text, position)
        node = nil
        htm.remember(text, metadata: metadata(position), tags:, occurred_at: @document.date&.iso8601) { |node_id| note(htm, node = node_id, position) }
      rescue Sequel::NoExistingObject
        raise if there?(node) # else it was forgotten while the models read it, which is for the store to settle
      end

      def there?(node_id) = !HTM::Models::Node.where(id: node_id).empty?

      # Whose the memory is. When the document was removed meanwhile, it is nobody's.
      def note(htm, node_id, position)
        HTM.db.transaction(savepoint: true) { ::Piece.note(version_id: @version.id, position:, node_id:) }
      rescue Sequel::ForeignKeyConstraintViolation
        htm.forget(node_id) if ::Piece.where(node_id:).empty?
        raise
      end
    end
  end
end
