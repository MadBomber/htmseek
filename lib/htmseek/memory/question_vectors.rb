# frozen_string_literal: true

module Htmseek
  module Memory
    # The vectors of the questions that were asked last. HTM keeps what a search found, but not the vector it was
    # found with, so the same words in another search ask the model again. This is given to HTM in the place of its own
    # service for that, and asks the model only for words that are new.
    module QuestionVectors
      MOST = 100

      @kept  = {} # the one used last at the end
      @guard = Mutex.new

      module_function

      # What HTM#facets answers, which has no way to be given a vector
      #
      # @param htm [HTM]
      # @param words [String, nil]
      # @param by [Hash] as for HTM#facets, and so are the others
      # @return [Hash]
      def facets(htm, words, by: {}, except: [], ids: false, **matching)
        request = HTM::FacetRequest.build(words, matching, by:, except:, ids:)
        request.query.in_scope { htm.long_term_memory.count_facets(request.matching, embedding_service: self, **request.counting) }
      end

      # HTM asks its service this
      #
      # @param words [String]
      # @return [Array<Float>]
      def embed_query(words)
        key = key(words)
        @guard.synchronize { @kept[key] = @kept.delete(key) if @kept.key?(key) } || HTM.embed_query(words).tap { keep(key, it) }
      end

      # @param words [String]
      # @return [Boolean] whether no model has to be asked for them
      def known?(words) = @guard.synchronize { @kept.key?(key(words)) }

      def clear = @guard.synchronize { @kept.clear }

      # @param words [String]
      # @return [Array<String>] another one for another model
      def key(words) = [ words, *HTM::EmbeddingProfile.query_key ]

      # @param key [Array<String>]
      # @param vector [Array<Float>, nil] what is none is not kept
      def keep(key, vector)
        return if Array(vector).empty?

        @guard.synchronize do
          @kept[key] = vector
          @kept.shift if @kept.size > MOST
        end
      end
    end
  end
end
