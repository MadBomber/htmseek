# frozen_string_literal: true

module Htmseek
  module Memory
    # The part of Store that brings in line what is remembered already
    module Revising
      # Compares a document with what its source has now. What is said beside the
      # text is another at once; a new text waits to be imported, and the old one
      # is found until then.
      #
      # @param document [::Document]
      # @param given [Htmseek::Document]
      # @param replaces [Boolean] whether the older versions go when the new one is in the memory
      # @return [Boolean] whether its text is another
      def revise(document, given, replaces:)
        return false unless document.differs?(given)

        # It may be forgotten meanwhile
        change { !document.lock!.forgotten? && Annotation.new(document).call { document.revise(given, replaces:) } }
      end

      # Writes beside the memories what the documents have, as when another source lists them
      #
      # @param document_ids [Array<Integer>]
      # @return [void]
      def annotate(document_ids)
        documents = ::Document.where(id: document_ids).where(id: ::Version.where(current: true).select(:document_id)).all
        change { documents.each { Annotation.new(it).call } } if documents.any?
      end
    end
  end
end
