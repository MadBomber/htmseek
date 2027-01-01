# frozen_string_literal: true

require_relative "text"
require_relative "../mentions"

module Htmseek
  module Crew
    # An entity in the articles about something: which of them have it
    Mentioned = Data.define(:entity, :article_ids) do
      # @param entity [Dataset::Entity]
      # @param among [Array<Integer>] ids of the articles that count
      # @return [Mentioned, nil] nil when none of them has it
      def self.of(entity, among)
        both = entity.article_ids & among
        new(entity:, article_ids: both) if both.any?
      end

      def name  = entity.name
      def count = article_ids.size
      # How much of all that is written about it is about this
      def share = count.fdiv(entity.article_ids.size)
      # Those in the most articles first
      def rank  = [ -count, -share, name ]
    end

    # Which articles are about something, counted without a search: a word
    # search finds the best few memories, this finds all of them.
    #
    # An article is about "exercise" when its title or abstract has the word, or
    # when one of its entities or tags does ("exercise therapy").
    class Mentions
      def initialize(data) = @data = data

      # @param about [String, nil] nil or blank: all articles
      # @return [Array<Dataset::Article>] in the order of their dates
      def articles(about = nil)
        words = words_of(about)
        found = @data.articles
        found = found.select { |article| words.all? { haystack(article).include?(it) } } if words.any?
        found.sort_by { [ it.date.to_s, it.id ] }
      end

      # The entities in the articles about something, those in the most articles first
      #
      # @param about [String, nil]
      # @param type [String, nil] of the domain
      # @return [Array<Mentioned>]
      def entities(about = nil, type: nil)
        ids = articles(about).map(&:id)
        candidates(words_of(about), type).filter_map { Mentioned.of(it, ids) }.sort_by(&:rank)
      end

      # The proposition of an entity that says most about something
      #
      # @return [Dataset::Proposition, nil]
      def fact(entity, about, article_ids)
        facts = entity.proposition_ids.map { @data.proposition(it) }.select { article_ids.include?(it.article_id) }
        facts.max_by do |fact|
          text = fact.text
          [ Text.shared(text, about, ignored), text.size, -fact.id ]
        end
      end

      # The entity a name stands for; of several, the one in the most articles.
      # When none has the name, one with all of its words: "gemtuzumab" finds "gemtuzumab ozogamicin".
      #
      # @return [Dataset::Entity, nil]
      def entity(name)
        wanted = words_of(name)
        return if wanted.empty?

        found = named { it == wanted }
        found = named { Text.within?(wanted, it) } if found.empty?
        found.max_by { it.article_ids.size }
      end

      # @param text [String]
      # @return [Array<String>] the names of entities in it, as it writes them
      def named_in(text)
        names = @data.entities.flat_map { [ it.name, *it.aliases ] }.to_h { [ it, true ] }
        Htmseek::Mentions.split(text, names).filter_map { |piece, name| piece if name }
      end

      # The entities that are named together with one, in the most memories first
      #
      # @param entity [Dataset::Entity]
      # @return [Array<Dataset::Entity>]
      def beside(entity, limit: 8)
        id     = entity.id
        counts = named_together.select { it.include?(id) }.flatten.tally.except(id).map { |other, count| [ @data.entity(other), count ] }
        counts.sort_by { |other, count| [ -count, other.name, other.id ] }.first(limit).map(&:first)
      end

      private

      # @return [Array<Array<Integer>>] ids of what each memory names; one that was merged is the other one
      def named_together
        @named_together ||= @data.rows[:mentions].group_by { it[:node_id] }.select { |node_id, _rows| @data.article_of(node_id) }
                                 .map { |_node_id, rows| rows.filter_map { @data.entity(it[:entity_id])&.id }.uniq }
      end

      def ignored = @ignored ||= @data.domain.briefing.ignored

      # @return [Array<String>] the words of a text that matter in the domain
      def words_of(text) = Text.words(text, ignored)

      # The entities of a type, without the subject itself
      #
      # @param words [Array<String>] of the subject
      def candidates(words, type)
        found = @data.entities
        found = found.select { it.type == type } if type
        found.reject { Text.within?(words, words_of(it.name)) }
      end

      # @yieldparam words [Array<String>] of one name that an entity goes by
      # @return [Array<Dataset::Entity>] those with a name the block accepts
      def named(&) = @data.entities.select { |entity| [ entity.name, *entity.aliases ].map { words_of(it) }.any?(&) }

      # @return [Hash{String => true}] the words an article is found by
      def haystack(article) = (@haystacks ||= {})[article.id] ||= words_of(all_said_of(article)).to_h { [ it, true ] }

      def all_said_of(article)
        entities = article.entity_ids.filter_map { @data.entity(it)&.name }
        tags     = article.tag_ids.filter_map { @data.tag(it)&.label }
        [ article.title, article.text, *entities, *tags ].join(" ")
      end
    end
  end
end
