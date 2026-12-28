# frozen_string_literal: true

module Htmseek
  module Memory
    # Whose a memory is, as HTM knows it: document_id in its metadata. HTM counts by
    # that, so it is always a document that is there and has the memory in its current
    # text. Several may have it; it is then that of the first of them. A memory that
    # nobody has yet, as while it is stored, says no document and is not counted.
    #
    # The other documents that have it are not found by a search while the first is there.
    # Only its terms are those of all of them.
    class Holding
      # Every live document with the memories of its current text
      #
      # @return [Sequel::Dataset] document_id, version_id, node_id, position
      def self.current
        ::Piece.dataset.naked.join(:htmseek_versions, { id: :version_id, current: true }).join(:htmseek_documents, id: :document_id)
               .where(forgotten_at: nil).select(:document_id, :version_id, :node_id, :position).from_self
      end

      # @param node_ids [Array<Integer>] of the namespace
      def initialize(node_ids)
        @node_ids = node_ids
        @drafts   = Hash.new { |drafts, (document, version)| drafts[[ document, version ]] = Draft.new(::Document[document], ::Version[version]) }
      end

      # Gives each memory to the document that it belongs to now, and lets go of those that nobody
      # has any more. Nothing of what was said of the former document stays. Within a change of the store.
      #
      # @return [void]
      def settle
        wrong.each { |node_id, former| write(node_id, first[node_id], former || before.key?(node_id) ? of_htm : :metadata) }
        before.each { |node_id, documents| untag(node_id, paths(::Document.where(id: documents).all)) }
      end

      # @return [Boolean] whether there is something to settle
      def wrong? = wrong.any?

      # Takes terms from a memory and from the propositions that had them of it, but for those of a document
      # that has it. For good: HTM would bring them back with the memory.
      #
      # @param paths [Array<String>]
      # @return [void]
      def untag(node_id, paths)
        lost = paths - paths(::Document.where(id: having(node_id)).all) if paths.any?
        return if lost.blank?

        links = HTM::Models::NodeTag.with_deleted.where(tag_id: HTM::Models::Tag.where(name: lost).select(:id))
        links.where(node_id: propositions(node_id)).exclude(from_another(node_id)).delete
        links.where(node_id:).delete
      end

      private

      # @return [Hash{Integer => Integer, nil}] memory => the document it says, where that is not the right one
      def wrong
        said = HTM::Models::Node.where(id: @node_ids).select_hash(:id, Sequel.lit("(metadata ->> 'document_id')::bigint").as(:said))
        said.reject { |node_id, document_id| document_id == first[node_id]&.fetch(:document_id) }
      end

      # @return [Hash{Integer => Hash}] memory => the first document that has it, and as which piece
      def first
        @first ||= self.class.current.where(node_id: @node_ids).order(:document_id, :position).all.group_by { it[:node_id] }.transform_values(&:first)
      end

      def propositions(node_id) = HTM::Models::Node.extracted_propositions.from_sources([ node_id ]).select(:id)

      # @return [Object] SQL, whether a proposition has the tag of another memory as well
      def from_another(node_id)
        source, link = Sequel[:source], Sequel[:link]
        HTM.db[Sequel[:node_links].as(:link)].join(Sequel[:node_tags].as(:source), node_id: :to_node_id).exclude(link[:to_node_id] => node_id)
           .where(link[:kind] => "derived_from", link[:from_node_id] => Sequel[:node_tags][:node_id], source[:tag_id] => Sequel[:node_tags][:tag_id], source[:deleted_at] => nil)
           .select(1).exists
      end

      def having(node_id) = self.class.current.where(node_id:).select(:document_id)

      # @return [Hash{Integer => Array<Integer>}] memory => the documents that had it and have it no more, or not yet
      def before
        @before ||= begin
          noted  = ::Piece.dataset.naked.join(:htmseek_versions, id: :version_id).where(node_id: @node_ids).select(:node_id, :document_id)
          having = self.class.current.where(node_id: @node_ids).select(:node_id, :document_id)
          noted.except(having).select_hash_groups(:node_id, :document_id)
        end
      end

      # Its time ends when it began: HTM stretches that of a memory over those it merges into it
      #
      # @param holder [Hash, nil] of first; nil: nobody
      # @param kept [Object] SQL, what stays of its metadata. A memory that no document has had, as one
      #   from before there were documents, keeps all it has; else only what HTM wrote stays.
      def write(node_id, holder, kept)
        document_id, version_id, position = holder&.values_at(:document_id, :version_id, :position)
        draft = @drafts[[ document_id, version_id ]] if holder
        HTM::Models::Node.where(id: node_id).update(metadata: Sequel.lit("? || ?::jsonb", kept, JSON.generate(draft&.metadata(position).to_h)), occurred_at: draft&.time || :created_at, occurred_until: nil)
      end

      def of_htm = Sequel.lit("(SELECT coalesce(jsonb_object_agg(key, value), '{}') FROM jsonb_each(metadata) WHERE key = ANY (?))", Sequel.pg_array(Facet::OF_HTM, :text))

      def paths(documents) = Filing.paths(documents.flat_map(&:terms))
    end
  end
end
