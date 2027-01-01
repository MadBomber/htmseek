# frozen_string_literal: true

module Htmseek
  class ResultSet
    # What has to be known about a collection to count in it. Looked up once for a
    # request, so that all of an answer is about the same revision.
    class Place
      READ = %w[results_shown column_values graph_limit graph_most search_by_meaning meaning_from].freeze # settings that change an answer

      attr_reader :collection, :revision

      # @param collection [::Collection]
      # @param registry [Registry]
      def initialize(collection, registry)
        @collection = collection
        @registry   = registry
        @revision   = collection.revision
      end

      def within(&) = collection.within(&)

      # @return [Array<String>] what went wrong with a model during this request, in words for the page
      def troubles = @troubles ||= []

      # @return [Hash{String => Object}] those of the core
      def settings = @settings ||= Settings.section("core")

      # What an answer depends on beside the query and the documents
      #
      # @return [Array]
      def digest = [ collection.id, revision, settings.values_at(*READ), sources, @registry.digest ]

      # @return [Hash{Integer => String}] the names of the attached sources
      def sources = rows.to_h { it.values_at(:id, :name) }

      # @return [Array<Facet>] all that are declared for its kinds of sources
      def facets = @facets ||= @registry.facets_for(kinds:)

      # @param source [Boolean] whether the one by source is wanted whatever their number, as a search is narrowed by it
      # @return [Array<Matching::Column>] the facets that are counted for every search. By source only when there are two
      def columns(source: false)
        offered = facets.select(&:narrow)
        offered = offered.reject { it.key == Core::SOURCE.key } if rows.size < 2 && !source
        offered.map { Matching::Column.new(it) }
      end

      # @return [Array<Vocabulary>]
      def vocabularies = @vocabularies ||= @registry.vocabularies_for(domain: collection.domain, kinds:)

      # @return [Domain] the general one when its own is not installed any more
      def domain = collection.reading_domain || Core::GENERAL

      private

      def kinds = rows.map { it[:kind] }.uniq

      def rows = @rows ||= HTM.db[:htmseek_sources].where(collection_id: collection.id).order(:kind, :id).select(:id, :name, :kind).all
    end
  end
end
