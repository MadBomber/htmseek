# frozen_string_literal: true

require_relative "evidence"
require_relative "mentions"

module Htmseek
  module Crew
    # What the librarians look things up in: HTM's searches and entities, the
    # counts of the dataset, and the answers that were kept. Everything comes
    # back as Evidence.
    class Library
      ROBOT = "Atlas Librarian"
      # nomic-embed-text gives unrelated text about 0.56 and related text 0.68
      # and more. Below this, only a good match of the words counts.
      CLOSE = 0.62
      WORDS = 0.3

      # Hybrid search asks a model for the tags of every question, which takes
      # four to seven seconds here. The tags whose names are in the question do
      # as well, at once. Goes on one HTM instance's long-term memory.
      module NamedTags
        # @param words [Array<Array(String, Array<String>)>] each tag's name, and the words of its label
        # @param ignored [Array<String>] see Briefing
        def name_tags(words, ignored = Text::NONE) = (@named_tags, @ignored = words, ignored)

        def query_tag_matches(query)
          words = Text.words(query, @ignored)
          { extracted: [], matched: @named_tags.to_a.filter_map { |name, label| name if Text.within?(label, words) } }
        end
      end

      def initialize(data, kept:)
        @data     = data
        @kept     = kept
        @mentions = Mentions.new(data)
      end

      attr_reader :mentions

      # Else an error message would have the whole dataset in it
      def inspect = "#<#{self.class}>"

      # HTM's hybrid search, without what is only the least unrelated
      #
      # @return [Array<Evidence>] articles and propositions, the best first
      def search(query, limit: 10) = evidence(recall(query, strategy: :hybrid, limit:).select { related?(it) })

      # Needs no model at all
      def search_words(query, limit: 12) = evidence(recall(query, strategy: :fulltext, limit:))

      # What HTM knows about an entity, with memories that mention it
      #
      # @param name [String] a name or an alias
      # @param about [String] the question, which decides what memories are taken
      # @return [Hash, nil] entity:, aliases:, articles:, related: names, evidence:; nil for a name nobody mentions
      def entity(name, about:, limit: 5)
        entity  = @mentions.entity(name) or return
        { entity:, aliases: entity.aliases, articles: entity.article_ids.size, related: related(entity.id), evidence: facts(entity, about, limit).filter_map { Evidence.of(it.id, @data) } }
      end

      # The entities of one type in the articles about something, each with the memory that says most about it
      #
      # @param limit [Integer] how many get their memory
      # @return [Array<Hash>] all of them: entity:, articles: Integer, evidence: Evidence or nil
      def entities(about:, type:, limit: 12)
        @mentions.entities(about, type:).each_with_index.map do |found, rank|
          { entity: found.entity, articles: found.count, evidence: (memory_of(found, about) if rank < limit) }
        end
      end

      # @param ids [Array<Integer>]
      # @return [Array<Evidence>] those memories that are still there
      def memories(ids) = ids.filter_map { Evidence.of(it, @data) }

      # Answers that were kept and have to do with a question
      #
      # @return [Array<Earlier>]
      def kept(question) = @kept.recall(question, ignored:)

      private

      def ignored = @data.domain.briefing.ignored

      # @param found [Mentioned]
      # @return [Evidence, nil] what says most about it: one of its propositions, else its first article
      def memory_of(found, about)
        article_ids = found.article_ids
        fact        = @mentions.fact(found.entity, about, article_ids)
        Evidence.of(fact&.id || @data.article(article_ids.first).node_id, @data)
      end

      # @return [Array<String>] names of the entities it occurs with
      def related(entity_id) = Memory.with(ROBOT) { |htm| htm.related_entities(entity_id, limit: 8) }.map { it[:name] }

      # @return [Array<Dataset::Proposition>] the entity's, those closest to the question first
      def facts(entity, about, count)
        entity.proposition_ids.map { @data.proposition(it) }.max_by(count) { |fact| [ Text.shared(fact.text, about, ignored), fact.id ] }
      end

      def recall(query, **)
        Memory.with(ROBOT) do |htm|
          Library.name_tags(htm, @data)
          htm.recall(query, raw: true, **)
        end
      end

      # @param htm [HTM]
      # @param data [Htmseek::Dataset, nil] nil: no tags
      def self.name_tags(htm, data)
        ignored = data ? data.domain.briefing.ignored : Text::NONE
        store = htm.long_term_memory
        store.extend(NamedTags) unless store.is_a?(NamedTags)
        store.name_tags(data ? data.tags.map { [ it.name, Text.words(it.label, ignored) ] } : [], ignored)
      end

      def related?(row) = row["similarity"].to_f >= CLOSE || row["text_rank"].to_f >= WORDS
      def evidence(rows) = rows.filter_map { Evidence.of(it["id"], @data, status: it["epistemic_status"], found: it["content"]) }.group_by(&:id).values.map { it.reduce(:with_passages_of) }
    end
  end
end
