# frozen_string_literal: true

module Htmseek
  module Memory
    # Whose a memory is, as HTM knows it: document_id in its metadata. HTM counts by
    # that, so it is always a document that is there and has the memory in its current
    # text. Several may have it; it is then that of the first of them. A memory that
    # nobody has yet, as while it is stored, says no document and is not counted.
    #
    # The other documents that have it are not found by a search while the first is there.
    class Holding
      # Every live document with the memories of its current text
      #
      # @return [Sequel::Dataset] document_id, version_id, node_id, position
      def self.current
        ::Piece.dataset.naked.join(:htmseek_versions, { id: :version_id, current: true }).join(:htmseek_documents, id: :document_id)
               .where(forgotten_at: nil).select(:document_id, :version_id, :node_id, :position).from_self
      end

      # @param node_ids [Array<Integer>] of the namespace
      def initialize(node_ids) = @node_ids = node_ids

      # Gives each memory to the document that it belongs to now. Within a change of the store.
      #
      # @return [void]
      def settle
        said.each do |node_id, former|
          holder = first[node_id]
          next if former == holder&.fetch(:document_id)

          holder ? hand(holder, former) : let_go(node_id)
        end
      end

      private

      # @return [Hash{Integer => Integer, nil}] memory => the document it says
      def said = HTM::Models::Node.where(id: @node_ids).select_hash(:id, Sequel.lit("(metadata ->> 'document_id')::bigint").as(:said))

      # @return [Hash{Integer => Hash}] memory => the first document that has it, and as which piece
      def first
        @first ||= self.class.current.where(node_id: @node_ids).order(:document_id, :position).all.group_by { it[:node_id] }.transform_values(&:first)
      end

      def let_go(node_id) = HTM::Models::Node.where(id: node_id).update(metadata: Sequel.lit("metadata - 'document_id'"))

      # All that the former one said goes. What HTM wrote stays, and of a memory that was nobody's everything.
      def hand(holder, former)
        document_id, version_id, node_id, position = holder.values_at(:document_id, :version_id, :node_id, :position)
        document = ::Document[document_id]
        now      = JSON.generate(Draft.new(document, ::Version[version_id]).metadata(position))
        kept     = former ? Sequel.lit("(SELECT coalesce(jsonb_object_agg(key, value), '{}') FROM jsonb_each(metadata) WHERE key = ANY (?))", Sequel.pg_array(Facet::OF_HTM, :text)) : :metadata
        HTM::Models::Node.where(id: node_id).update(metadata: Sequel.lit("? || ?::jsonb", kept, now), occurred_at: document.date&.to_time || :created_at)
        untag(node_id, former) if former
      end

      # The former one's terms go too, but for those of a document that has the memory
      def untag(node_id, former)
        holders = ::Document.where(id: self.class.current.where(node_id:).select(:document_id)).all
        lost    = paths(::Document.where(id: former).all) - paths(holders)
        HTM::Models::NodeTag.where(node_id:, tag_id: HTM::Models::Tag.where(name: lost).select(:id)).update(deleted_at: Time.now) if lost.any?
      end

      def paths(documents) = documents.flat_map(&:terms).filter_map { HTM::TagVocabulary.heading(it["code"], it["vocabulary"])&.path }
    end
  end
end
