# frozen_string_literal: true

module Htmseek
  class ResultSet
    # What is wrong when a model does not answer, in words for the page
    module Trouble
      module_function

      # @param error [StandardError]
      # @return [String]
      def words(error, config = HTM.config)
        embedding, tag = config.embedding.model, config.tag.model
        case error
        when HTM::EmbeddingError          then "The embedding model does not answer, and this search needs it. Load #{embedding} in LM Studio, then search again."
        when HTM::TagError                then "The model that reads your question for tags does not answer. Load #{tag} in LM Studio, then search again."
        when HTM::CircuitBreakerOpenError then "A model this search needs did not answer several times, so HTM waits a minute before it asks again. It needs #{embedding} and, for the hybrid search, #{tag}."
        else "HTM could not search: #{error.message}"
        end
      end
    end
  end
end
