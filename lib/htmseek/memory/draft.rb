# frozen_string_literal: true

module Htmseek
  module Memory
    # A document as HTM is given it: cut into pieces, and what goes beside each once
    # the version is the current one (Annotation). Until then no search counts them.
    class Draft
      # Goes on the HTM instance that stores documents. Their tags come with the Annotation.
      module StoredOnly
        private

        def enrich(*, **) = nil
      end

      # @param date [Date, nil] of a document
      # @return [Time, nil] of its memories: HTM has times only
      def self.time_of(date) = date&.to_time

      # @param declared [Array<String>] keys of the facets of its kind
      # @param had [Array<String>] of those that have a value
      # @param dated [Boolean]
      # @return [Array<String>] what a document does not have, in the order of the bytes; Settling says the same in SQL
      def self.lacks(declared, had, dated) = [ *(declared - had), *(Core::NO_DATE unless dated) ].sort

      # @param document [::Document]
      # @param version [::Version] whose text it is
      def initialize(document, version)
        @document = document
        @version  = version
      end

      # The memory of each piece is noted at once, so that a second try goes on
      # where the first one stopped. No step is asked for: that is for later, when the
      # version is the current one (Steps.ask).
      #
      # @param htm [HTM]
      # @return [void]
      def put_into(htm)
        htm.extend(StoredOnly)
        known = @version.pieces_dataset.where(node_id: HTM::Models::Node.select(:id)).select_map(:position)
        cut.each_with_index { |text, position| put(htm, text, position) unless known.include?(position) }
      end

      # @return [Array<String>] what is remembered, each a memory of its own; the first begins with the title
      def cut = whole.size <= Settings.get("core", "whole_up_to") ? [ whole ] : HTM::Loaders::MarkdownChunker.new.chunk(whole)

      # @return [String] title and text
      def whole = self.class.titled(@document.title, @version.text)

      # @param title [String]
      # @param text [String]
      # @return [String] both; the text alone when it begins with the title, which ends there where a word does
      def self.titled(title, text) = text.match?(/\A#{Regexp.escape(title)}(?![[:word:]])/) ? text : "#{title}\n\n#{text}"

      # @param piece [Integer] its position
      # @return [Hash] what HTM keeps beside the text: every facet that has a value, and what the core
      #   adds. By source is counted with source_ids. HTM gives a memory without a date the time it was
      #   stored; only one that is dated belongs to a year. What it does not have is said too, see .lacks.
      def metadata(piece)
        row, described = described_row, Described.new
        kind   = row.kind
        facets = described.facets(row).except(*Described::UNSAID)
        dated  = !@document.date.nil?
        { **facets, "document_id" => @document.id, "piece" => piece, "kind" => kind, "source_ids" => row.source_ids,
          Core::LACKS.key => self.class.lacks(described.keys(kind), facets.keys, dated), **(dated ? { "dated" => true } : {}) }
      end

      # @return [Time, nil] of its memories; nil: when they were stored
      def time = self.class.time_of(@document.date)

      # @return [String] the robot that reads such documents, known by the kind of source
      def reader = "#{Htmseek.registry.source(@document.kind)&.about&.title || "Document"} Reader"

      private

      def described_row
        Described::Row.new(**@document.values.slice(:kind, :key, :title, :address, :date, :facets, :details), text: @version.text, source_ids: @document.source_ids)
      end

      def put(htm, text, position)
        node = nil
        htm.remember(text, occurred_at: @document.date&.iso8601) { |node_id| note(htm, node = node_id, position) && disown(node_id) }
      rescue Sequel::NoExistingObject
        raise if there?(node) # else it was forgotten by then, which is for the store to settle
      end

      # HTM brings a forgotten memory back when its text comes again. If it still says whose it was, it is counted at once.
      def disown(node_id)
        return unless Holding.new([ node_id ]).wrong?

        HTM.db.transaction do
          HTM::NodeMerge.lock
          Holding.new([ node_id ]).settle
        end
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
