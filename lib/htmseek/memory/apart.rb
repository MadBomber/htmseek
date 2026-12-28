# frozen_string_literal: true

require_relative "../free_tags"

module Htmseek
  module Memory
    # Keeps HTM away from the tags that come with the documents (FreeTags). HTM leaves the terms of
    # its own lists alone, but of these it knows nothing: it would show them to the model as examples
    # to use again, let the model make new ones among them, and ask a robot which two are one.
    module Apart
      # Goes before HTM::TagUsage: the examples in the prompt that makes tags
      module Examples
        # HTM's own query, without these: taken out of its answer, they would leave fewer examples, or none
        def sample_names(limit: 100, max_share: HTM.config.tag_max_sample_share)
          return super if FreeTags.vocabularies.empty?

          tags = HTM::Models::Tag.exclude(FreeTags.among(:name)).order(Sequel.desc(:created_at)).limit(limit)
          tags = tags.exclude(id: overused_ids(max_share)) if max_share < 1.0
          tags.select_map(:name)
        end
      end

      # Goes before HTM::LongTermMemory: the examples in the prompt that looks for tags in a question
      module Popular
        private

        def base_popular_tags_query = super.exclude(FreeTags.among(Sequel[:tags][:name]))
      end

      # Goes before HTM::TagService: what a model answered
      module Answers
        # @return [String, nil] why it cannot be a tag
        def tag_problem(tag) = super || ("Only documents have tags there" if FreeTags.owner(tag))
      end

      # Goes before the tag curator
      module Pairs
        private

        # HTM's own query, without these: they begin alike, so thousands of them would be millions of pairs
        def similar_pairs(limit)
          return super if FreeTags.vocabularies.empty?

          apart = %w[a b].map { FreeTags.among(Sequel[it.to_sym][:name]) }
          HTM::Namespace.fetch(<<~SQL, *apart, setting(:min_similarity).to_f, limit).all
            SELECT a.name AS a, b.name AS b, similarity(a.name, b.name) AS similarity
            FROM tags a JOIN tags b ON a.id < b.id
            WHERE a.deleted_at IS NULL AND b.deleted_at IS NULL AND IN_NAMESPACE(a) AND IN_NAMESPACE(b) AND NOT ? AND NOT ?
              AND (a.vocabulary_term_id IS NULL OR b.vocabulary_term_id IS NULL) AND similarity(a.name, b.name) >= ?
              AND b.name NOT LIKE a.name || ':%' AND a.name NOT LIKE b.name || ':%'
            ORDER BY similarity DESC LIMIT ?
          SQL
        end
      end

      HTM::TagUsage.singleton_class.prepend(Examples)
      HTM::LongTermMemory.prepend(Popular)
      HTM::TagService.singleton_class.prepend(Answers)
      HTM::Robots::Teams::TagCurator.prepend(Pairs)
    end
  end
end
