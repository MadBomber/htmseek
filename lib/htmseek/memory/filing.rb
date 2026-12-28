# frozen_string_literal: true

require_relative "../free_tags"

module Htmseek
  module Memory
    # Which tags the terms of a document are. A term of a list is the tag that HTM has for it, one of an
    # open vocabulary is made into a tag. Anything else is no tag.
    #
    # The tags made for a document are written down, as they are what has to be taken away one day: by then
    # the vocabulary may have another prefix, or be gone.
    module Filing
      module_function

      # @param document [::Document]
      # @return [Array<String>] names of the tags that it is to have now
      def due(document) = document.terms.then { |terms| headings(terms).map(&:path) | FreeTags.filed(terms).map(&:path) }

      # @param documents [Array<::Document>]
      # @return [Array<String>] names of the tags that they were given
      def given(documents) = headings(documents.flat_map(&:terms)).map(&:path) | HTM.db[:htmseek_filings].where(document_id: documents.map(&:id)).select_map(:path)

      # Writes down which tags a document is given
      #
      # @param document [::Document]
      # @return [void]
      def note(document)
        id, collection_id = document.values.values_at(:id, :collection_id)
        rows  = FreeTags.filed(document.terms).map { [ id, collection_id, it.path, Sequel.pg_array(it.names, :text) ] }
        noted = HTM.db[:htmseek_filings].where(document_id: id)
        noted.delete
        HTM.db[:htmseek_filings].import(%i[document_id collection_id path names], rows)
      end

      # @param terms [Array<Hash>] "vocabulary" and "code" of each
      # @return [Array<HTM::Models::VocabularyTerm>] those of lists that HTM has
      def headings(terms) = terms.map { it.values_at("code", "vocabulary") }.filter_map { |code, list| HTM::TagVocabulary.heading(code, list) unless FreeTags.vocabulary(list) }
    end
  end
end
