# frozen_string_literal: true

require "forwardable"
require_relative "observatory/slice"
require_relative "observatory/change"
require_relative "observatory/entity_grid"
require_relative "observatory/headings"
require_relative "observatory/layout"
require_relative "observatory/meaning"
require_relative "observatory/people"
require_relative "observatory/ring"
require_relative "observatory/tables"
require_relative "observatory/timeline"

module Htmseek
  # The numbers behind the charts of the Observatory view. All of them are about
  # one slice of the articles: those of some years, of one topic, and that name
  # an entity of one type. A row of every chart says which articles it counts,
  # so the page can light up the same articles in all of them.
  class Observatory
    extend Forwardable

    # What the embeddings say, worked out once for each reading of the database
    #
    # @return [Observatory::Layout::Field]
    def self.field(dataset, db = HTM.db)
      @guard.synchronize do
        @fields.delete_if { |known, _field| !known.equal?(dataset) }
        @fields[dataset] ||= Layout.field(Layout.vectors(db, dataset.articles.map(&:id)))
      end
    end
    @guard  = Mutex.new
    @fields = {}.compare_by_identity

    # @!method articles
    #   @return [Array<Dataset::Article>]
    def_delegators :@slice, :articles

    # @param dataset [Dataset]
    # @param from [Integer, nil] first year
    # @param to [Integer, nil] last year
    # @param topic [Integer, nil]
    # @param type [String, nil] an entity type: articles that name one of it,
    #   and in the charts of entities only those
    def initialize(dataset, from: nil, to: nil, topic: nil, type: nil)
      @slice = Slice.new(dataset, Filter.new(from:, to:, topic:, type:))
    end

    # @return [Hash] all charts that need no embeddings
    def charts
      { slice:, topics:, time:, entities:, ring:, mesh: Headings.tree(@slice.headings), change:, journals:, teams:, facts:, names: }
    end

    # @param field [Layout::Field] see .field
    # @return [Hash] the map, and how alike the topics are
    def meaning(field) = { map: map(field), likeness: likeness(field) }

    # What the filters can be set to, whatever they are set to now
    def slice
      dataset = @slice.dataset
      all     = dataset.articles
      { articles: articles.size, of: all.size, years: all.filter_map(&:year).minmax,
        types: dataset.entities.map(&:type).tally.sort_by { |type, count| [ -count, type ] }.map(&:first) }
    end

    # @return [Array<Hash>] the topics that have an article here; short: the first term of the name
    def topics
      @slice.topics.map do |topic|
        id, name, articles = topic.to_h.values_at(:id, :name, :article_ids)
        { id:, name:, short: name.split(", ").first.sub(/\A[[:lower:]]/, &:upcase), articles: }
      end
    end

    # @return [Hash] see Timeline
    def time = Timeline.of(articles)

    # @return [Hash] see EntityGrid; limit: how many entities
    def entities(**) = EntityGrid.of(@slice, **)

    # @return [Hash] see Ring; limit: how many entities, shared: articles that two must share
    def ring(**) = Ring.of(@slice, **)

    # @return [Hash] see Change
    def change = Change.of(@slice)

    # @return [Hash] see Tables; the same goes for the next three
    def journals(**) = Tables.journals(articles, **)
    def teams        = Tables.teams(articles)
    def facts        = Tables.facts(articles)
    def names        = Tables.names(@slice.namings)

    # @return [Hash] see Meaning#map
    def map(field) = Meaning.new(@slice, field).map

    # @return [Hash] see Meaning#likeness
    def likeness(field) = Meaning.new(@slice, field).likeness
  end
end
