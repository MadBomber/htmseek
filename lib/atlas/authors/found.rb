# frozen_string_literal: true

module Atlas
  class Authors
    # What a search found. words: those looked for, corrected when nothing had the typed ones;
    # places: person, article id and affiliation
    Found = Data.define(:words, :corrected, :people, :places) do
      def initialize(people: [], places: [], **) = super

      def none?      = people.empty? && places.empty?
      def name       = words.join(" ")
      def most_first = people.sort_by { [ -it.article_ids.size, it.name ] }

      # @return [Array<Integer>] articles by the people or from the places
      def article_ids = people.flat_map(&:article_ids) | institution_article_ids
      def institution_article_ids = places.map { it[1] }.uniq

      # @return [Hash, nil] how much there is from the institution
      def institution = ({ articles: institution_article_ids.size, authors: staff.size } if places.any?)

      # @return [Array<Hash>] the institution's authors, those with the most articles first
      def staff
        own = places.group_by(&:first).map { |person, rows| { name: person.name, articles: rows.map { it[1] }.uniq.size } }
        own.sort_by { [ -it[:articles], it[:name] ] }
      end

      # @return [Array<String>] the institution as it is written, the commonest first
      def affiliations = places.map(&:last).tally.sort_by { |text, count| [ -count, text ] }.map(&:first)

      # @return [Hash] the institution, without its articles
      def portrait = { kind: "institution", name:, places: affiliations, authors: staff }
    end
  end
end
