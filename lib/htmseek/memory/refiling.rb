# frozen_string_literal: true

module Htmseek
  module Memory
    # Gives the documents the tags that their terms say now, where no reading would: a document is written to only
    # when its source has another, so one that was stored before a vocabulary was open, lost it, or got another
    # prefix would keep what it had. It looks at every document that is not forgotten, which costs little, and
    # writes those whose filings differ from their terms, which costs a moment each. So it may be stopped anywhere
    # and begun again, and a second pass writes nothing.
    class Refiling
      PART = 10    # documents at a change: no longer is the memory kept from all others
      SCAN = 1_000 # documents that are looked at together

      # @param collection [::Collection]
      # @param store [#annotate]
      def initialize(collection, store: Store.new(collection))
        @collection = collection
        @store      = store
      end

      # @return [Integer] how many documents were written
      def call
        return 0 unless due?

        parts.sum { |ids| ids.each_slice(PART).sum { write(it) } }
      end

      # @return [Boolean] whether any document can have such a tag, or has one
      def due?
        @collection.within { FreeTags.vocabularies.any? } || !filings.empty?
      end

      # @return [Enumerator<Array<Integer>>] the documents that have other tags than their terms say, by their numbers
      def parts
        Enumerator.new do |found|
          last = 0
          while (page = documents.where { id > last }.limit(SCAN).all).any?
            found << @collection.within { behind(page) }
            last = page.last.id
          end
        end
      end

      # @param documents [Array<::Document>]
      # @return [Array<Integer>] those of them
      def behind(documents)
        due   = documents.to_h { [ it.id, FreeTags.filed(it.terms).map(&:path) ] }
        filed = filings.where(document_id: due.keys).select_hash_groups(:document_id, :path)
        due.reject { |id, paths| paths.sort == filed.fetch(id, []).sort }.keys
      end

      private

      # @param ids [Array<Integer>] of documents
      # @return [Integer] how many
      def write(ids)
        @store.annotate(ids)
        ids.size
      end

      # Those that are in the memory, as Store#annotate takes them
      def documents
        ::Document.where(collection_id: @collection.id).live.where(id: ::Version.where(current: true).select(:document_id)).order(:id)
      end

      def filings = HTM.db[:htmseek_filings].where(collection_id: @collection.id)
    end
  end
end
