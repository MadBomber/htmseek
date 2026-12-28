# frozen_string_literal: true

module Htmseek
  module Caretakers
    # The things of a case side by side. A side: { kind:, id:, name:, text:,
    # facts: [String], ... }. text is what the page compares word for word.
    #
    # Each class reads the things of many cases at once (.of), and leaves out
    # what is gone meanwhile.
    module Sides
      # Two tags
      class Tags
        # @param dataset [Dataset]
        def initialize(dataset) = @dataset = dataset

        # @param kinds [Array<Kinds::TagPair>]
        # @return [Array<Array<Hash>>] the sides of each
        def of(kinds)
          rows = HTM::Models::Tag.where(name: kinds.flat_map(&:ends).uniq).all.to_h { [ it.name, it ] }
          uses = uses(rows.values.map(&:id))
          kinds.map { |kind| rows.values_at(*kind.ends).compact.map { side(it, uses.fetch(it.id, 0)) } }
        end

        # @param tag [HTM::Models::Tag]
        # @param uses [Integer] memories that have it
        def side(tag, uses)
          id, name, term = tag.values.values_at(:id, :name, :vocabulary_term_id)
          found = @dataset.tag(id)&.article_ids.to_a
          { kind: "tag", id:, name:, text: name, article_ids: found,
            facts: [ "On #{Words.plural(uses, "memory", "memories")} of #{Words.plural(found.size, "article")}", ("#{title_of(id)} term" if term) ].compact,
            examples: found.first(2).filter_map { @dataset.article(it)&.title } }
        end

        # @param id [Integer] of a tag
        # @return [String] what its vocabulary is called
        def title_of(id)
          name = @dataset.tag(id)&.vocabulary
          @dataset.vocabularies.find { it.name == name }&.title || name || "Vocabulary"
        end

        private

        def uses(ids) = HTM.db[:node_tags].where(tag_id: ids, deleted_at: nil).group_and_count(:tag_id).to_hash(:tag_id, :count)
      end

      # Two entities
      class Entities
        # @param dataset [Dataset]
        def initialize(dataset) = @dataset = dataset

        # @param kinds [Array<Kinds::EntityPair>]
        # @return [Array<Array<Hash>>] the sides of each
        def of(kinds)
          rows = HTM::Models::Entity.canonical.with_ids(kinds.flat_map(&:ends).uniq).all.to_h { [ it.id, it ] }
          kinds.map { |kind| rows.values_at(*kind.ends).compact.map { side(it) } }
        end

        # @param entity [HTM::Models::Entity]
        def side(entity)
          id, name, type = entity.values.values_at(:id, :name, :entity_type)
          known = @dataset.entity(id).to_h
          article_ids, aliases, proposition_ids = known.values_at(:article_ids, :aliases, :proposition_ids).map(&:to_a)
          { kind: "entity", id:, name:, type:, text: name, also: aliases - [ name ], article_ids:,
            facts: [ type.tr("_", " ").capitalize, "in #{Words.plural(article_ids.size, "article")}" ],
            examples: proposition_ids.first(2).filter_map { @dataset.proposition(it)&.text } }
        end
      end

      # Memories: two, or a group
      class Memories
        COLUMNS = %i[id content epistemic_status occurred_at access_count].freeze

        # @param dataset [Dataset] to say which article a proposition is from
        def initialize(dataset) = @dataset = dataset

        # @param kinds [Array<Kinds::Kind>]
        # @return [Array<Array<Hash>>] the sides of each
        def of(kinds)
          rows = HTM::Models::Node.where(id: kinds.flat_map(&:nodes).uniq).select(*COLUMNS).all.to_h { [ it.id, it ] }
          kinds.map { |kind| rows.values_at(*kind.nodes).compact.map { side(it) } }
        end

        # @param node [HTM::Models::Node]
        def side(node)
          id, content, *known = node.values.values_at(*COLUMNS)
          { **origin(id, content), facts: facts(*known) }
        end

        # @return [Hash] what the memory is: an article, a proposition from one, or neither
        def origin(id, content)
          article = @dataset.article_of(id)
          article ? from_article(article, id, content) : { kind: "proposition", id:, name: "Memory", article_ids: [], text: content }
        end

        private

        # @param article [Dataset::Article] the memory itself, or where it is from
        # @return [Hash]
        def from_article(article, id, content)
          own, title, date = article.to_h.values_at(:id, :title, :date)
          whole = @dataset.proposition(id).nil?
          { kind: whole ? "article" : "proposition", id:, name: [ title, date&.year ].compact.join(", "), article_ids: [ own ],
            text: whole ? "#{title}\n\n#{content.delete_prefix(title).strip}" : content }
        end

        def facts(status, occurred_at, recalled)
          [ HTM::Epistemics::WORDS.fetch(status).capitalize, occurred_at&.strftime("%b %Y"), ("recalled #{Words.plural(recalled, "time")}" if recalled.positive?) ].compact
        end
      end

      # A new memory, and the profile of whom it is about
      class News < Memories
        # @param kinds [Array<Kinds::ProfileNews>]
        def of(kinds) = super.zip(kinds).map { |sides, kind| [ *sides, profile_side(kind.entity_id, kind.profile) ] }

        private

        # @param profile [HTM::Profile]
        def profile_side(id, profile)
          { kind: "entity", id:, name: profile.entity.name, text: profile.entries.map(&:content).join("\n"),
            facts: [ Words.plural(profile.count, "entry", "entries") ] }
        end
      end

      TEAMS = { "tag_curator" => Tags, "consolidator" => Memories, "contradiction_detector" => Memories, "archivist" => Memories,
                "entity_curator" => Entities, "profile_keeper" => News }.freeze
    end
  end
end
