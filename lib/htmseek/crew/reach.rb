# frozen_string_literal: true

require "digest"
require_relative "evidence"

module Htmseek
  module Crew
    # What one run may read: the documents that match the query it was asked with, and
    # what hangs on them. This is the one place that the crew gets anything of the memory
    # from: the Library looks things up here, and charts count what is in #data. So no
    # tool can return, cite or count anything else, and none has to remember that.
    #
    # data  - Dataset of these documents, in which nothing else exists
    # query - as it stands in the address; "" for the whole collection
    # total - how many documents match; there may be more than are read
    Reach = Data.define(:data, :query, :total) do
      # @param set [ResultSet]
      # @return [Reach] a collection is read whole, however large it is; of what matches a query, the first ResultSet::KEPT
      def self.of(set)
        query = set.query
        whole = query.empty?
        new(data: whole && !set.complete? ? Dataset.for(set.collection) : set.dataset, query: (whole ? "" : query.on_page(1).to_s), total: set.total)
      end

      # @param data [Dataset]
      # @return [Reach] all that is in it
      def self.whole(data) = new(data:, query: "", total: data.articles.size)

      # For error messages: not all that it holds
      def inspect = "#<#{self.class} #{query.inspect}>"

      # @return [Boolean] whether it is all of the collection
      def whole? = query.empty?

      # @return [Integer] documents that are read
      def read = data.articles.size

      # @return [Hash] for the page
      def card = { query:, total:, read: }

      # @param node_id [Integer] a memory's
      # @param known [Hash] see Evidence.of
      # @return [Evidence, nil] nil for what is of none of these documents
      def evidence(node_id, **known) = Evidence.of(node_id, data, **known)

      # HTM's recall, which finds nothing outside: it is not left out afterwards, for then
      # the best of the others would have taken the places
      #
      # @param options of HTM#recall
      # @return [Array<Hash>] rows
      def recall(query, **)
        Memory.with(Library::ROBOT) do |htm|
          Library.name_tags(htm, data)
          Confined.to(memories, htm.long_term_memory)
          htm.recall(query, raw: true, **)
        end
      end

      # Whether something that was written before rests on nothing else. What says nothing of
      # where it is from does not count.
      #
      # @param documents [Array<Integer>]
      # @param memories [Array<Integer>]
      def holds?(documents, memories)
        whole? || (documents.any? && documents.all? { data.article(it) } && memories.all? { data.article_of(it) })
      end

      private

      # @return [Array<Integer>, nil] the memories of these documents; nil: all there are
      def memories = (data.keep(:memories) { [ *data.articles.flat_map(&:node_ids), *data.propositions.map(&:id) ].uniq.sort } unless whole?)
    end

    # Keeps the searches of one HTM instance to some memories. HTM has no option for that, and a
    # proposition does not say of which document it is; but every way it searches takes the same
    # filters, and this adds one, so it counts in SQL and in the key that an answer is kept by.
    module Confined
      # Stands where HTM has the scope of the tags
      #
      # inner - HTM::TagScope of the search itself
      Scope = Data.define(:ids, :inner) do
        def none? = false
        def conditions(node_id) = [ *inner.conditions(node_id), "#{node_id} = ANY('{#{ids.join(",")}}'::bigint[])" ]
        def cache_key = [ inner.cache_key, Digest::SHA256.hexdigest(ids.join(",")) ]
      end

      # @param ids [Array<Integer>, nil] nil: all
      # @param store [HTM::LongTermMemory]
      def self.to(ids, store)
        store.extend(self) unless store.is_a?(self)
        store.confine(ids)
      end

      def confine(ids) = @confined_to = ids

      def search(filters: HTM::SearchFilters.none, **) = super(filters: confined(filters), **)
      def search_fulltext(filters: HTM::SearchFilters.none, **) = super(filters: confined(filters), **)
      def search_hybrid(filters: HTM::SearchFilters.none, **) = super(filters: confined(filters), **)

      private

      # @param filters [HTM::SearchFilters]
      # @return [HTM::SearchFilters]
      def confined(filters) = @confined_to ? filters.with(tag_scope: Scope.new(ids: @confined_to, inner: filters.tag_scope)) : filters
    end
  end
end
