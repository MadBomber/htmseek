# frozen_string_literal: true

module Htmseek
  class Reader
    # A topic in the drawer. It is a group among all documents, so all of them have to be
    # read. Only the views from before the search show topics; it goes with them (step 4.7).
    class Topic
      # @param data [Dataset] of the whole collection
      def initialize(data) = @data = data

      # @param id [Integer] its position
      # @return [Hash, nil]
      def topic(id)
        topic = @data.topic(id) or return
        inside = topic.article_ids.map { @data.article(it) }
        {
          kind: "topic", id: topic.id, name: topic.name, articles: newest_first(inside), years: years(inside),
          entities: telling(inside, :entity_ids) { Briefs.entity(@data.entity(it)) }, tags: telling(inside, :tag_ids) { Briefs.tag(@data.tag(it)) }
        }
      end

      private

      # What the articles inside have more often than the others
      def telling(inside, field) = Contrast.new(@data.articles).distinctive(inside, field).map { |id, shares| { **yield(id), **shares } }

      def newest_first(articles) = articles.sort_by { [ it.date.to_s, it.id ] }.reverse.map { Briefs.article(it) }

      # @return [Array<Array(Integer, Integer)>] every year the memory covers and the articles in it
      def years(inside)
        counts = inside.filter_map(&:year).tally
        first, last = @data.articles.filter_map(&:year).minmax
        first ? (first..last).map { [ it, counts.fetch(it, 0) ] } : []
      end
    end
  end
end
