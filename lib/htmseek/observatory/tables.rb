# frozen_string_literal: true

module Htmseek
  class Observatory
    # The charts that are lists: journals, teams, how much each article says,
    # and how often the entities of each type are named
    module Tables
      JOURNAL_ROWS = 12
      TEAM_SIZE    = 3   # articles that make a team worth a row
      BANDS        = { "1 article" => 1..1, "2 articles" => 2..2, "3 or more" => 3.. }.freeze

      module_function

      # @param articles [Array<Dataset::Article>]
      # @return [Hash] rows: those with most articles; count: all of them; once: with one article
      def journals(articles, limit: JOURNAL_ROWS)
        by_name = articles.group_by { it.journal || "No journal given" }
        all     = by_name.map { |full, own| { name: full.split(" : ").first, full:, articles: own.map(&:id) } }
        { rows: all.sort_by { [ -it[:articles].size, it[:name].downcase ] }.first(limit), count: all.size, once: by_name.values.count(&:one?) }
      end

      # @return [Hash] rows: the teams with several articles; alone: articles that
      #   share no author with another; authors: distinct people
      def teams(articles)
        dated = articles.select(&:date)
        teams, authors = People.teams(dated).values_at(:teams, :authors)
        sizes = teams.map { it[:articles].size }
        { rows: teams.zip(sizes).filter_map { |team, size| team if size >= TEAM_SIZE }, alone: sizes.count(1), dated: dated.size, authors: }
      end

      # Is what was drawn from an article a matter of how much it says?
      #
      # @return [Hash] rows: one for each article; correlation: Spearman's
      def facts(articles)
        rows = articles.map { { article: it.id, title: it.title, words: it.abstract.split.size, facts: it.proposition_ids.size } }
        words, facts = %i[words facts].map { |column| rows.map { it[column] } }
        { rows:, correlation: Change.rank_correlation(words, facts)&.round(2) }
      end

      # @param namings [Array<Naming>]
      # @return [Array<Hash>] entities of each type by how many articles name them
      def names(namings) = namings.group_by(&:type).flat_map { |type, own| bands(type, own) }

      # @param namings [Array<Naming>] of one type
      # @return [Array<Hash>] one for each band that has an entity
      def bands(type, namings)
        rows = BANDS.values.each_with_index.map do |range, order|
          found = namings.select { range.cover?(it.size) }
          { type:, band: BANDS.keys[order], order:, count: found.size, of: namings.size, articles: found.flat_map(&:article_ids).uniq }
        end
        rows.reject { it[:count].zero? }
      end
    end
  end
end
