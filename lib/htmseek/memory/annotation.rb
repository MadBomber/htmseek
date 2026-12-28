# frozen_string_literal: true

require_relative "holding"
require_relative "settling"
require_relative "leftovers"

module Htmseek
  module Memory
    # What HTM keeps beside the memories of a document: its facets as metadata, its date
    # as their time, its terms as tags. Brings all in line with the document, within a change of
    # the store. A memory of several documents has the metadata of the first, see Holding:
    # from a memory to its documents one goes through the pieces.
    class Annotation
      # @param document [::Document]
      def initialize(document)
        @document = document
        @version  = ::Version.first(document_id: document.id, current: true)
      end

      # Does the block, which may change the document, and then writes what the
      # document has. What it had before the block and has no more is taken away. For one that is
      # forgotten nothing is written: its memories are another's, or gone.
      #
      # @return [Object, nil] of the block
      def call
        facets, tags = said
        answer       = yield if block_given?
        now          = said
        if @version && !@document.forgotten?
          describe(facets - now.first)
          tag(tags - now.last)
        end
        answer
      end

      private

      # @return [Array(Array<String>, Array<String>)] keys of what HTM keeps beside its text, also of
      #   the facets that are worked out, and names of its tags
      def said = [ @version ? Draft.new(@document, @version).metadata(0).keys : [], terms.map(&:path) ]

      # @return [Hash{Integer => Integer}] the memories of its current text => which piece each is
      def pieces = @pieces ||= @version.pieces_dataset.reverse(:position).select_hash(:node_id, :position)

      # @param lost [Array<String>] keys of facets that it has no more
      def describe(lost)
        Holding.new(pieces.keys).settle
        draft = Draft.new(@document, @version)
        dated = { occurred_at: draft.time, occurred_until: nil } if @document.date
        pieces.each do |node_id, position|
          metadata = Sequel.lit("(metadata - ?::text[]) || ?::jsonb", Sequel.pg_array(lost, :text), JSON.generate(draft.metadata(position)))
          wanted   = { metadata:, **dated.to_h }
          own(node_id).exclude(wanted).update(wanted)
        end
      end

      # @return [Sequel::Dataset] the memory, unless it is another document's
      def own(node_id) = HTM::Models::Node.where(id: node_id).where(Sequel.lit("metadata->>'document_id' = ?", @document.id.to_s))

      # @param lost [Array<String>] names of tags that it has no more
      def tag(lost)
        found = terms
        names = found.map(&:path)
        HTM::Models::Node.where(id: pieces.keys).select_map(:id).each do |node_id|
          HTM::Models::NodeTag.link_names(node_id:, names:) if names.any?
          Holding.new([ node_id ]).untag(node_id, lost)
        end
        found.each(&:claim_tag)
      end

      # @return [Array<HTM::Models::VocabularyTerm>] the document's, of vocabularies that HTM has
      def terms = @document.terms.filter_map { HTM::TagVocabulary.heading(it["code"], it["vocabulary"]) }
    end
  end
end
