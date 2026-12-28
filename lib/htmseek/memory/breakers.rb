# frozen_string_literal: true

module Htmseek
  module Memory
    # HTM's circuit breakers, one for each kind of model. One opens when its model did not answer some
    # times in a row; from then on HTM refuses each call for a while, then lets some through as a trial.
    # They belong to the process, and the jobs all run in one (bin/jobs).
    module Breakers
      SERVICES = { "searches by meaning" => HTM::EmbeddingService, "tags" => HTM::TagService,
                   "propositions" => HTM::PropositionService, "entities" => HTM::EntityService }.freeze

      module_function

      # @return [String, nil] what is wrong, while a model is not even asked
      def trouble(now = Time.now)
        what = SERVICES.select { |_, service| refuses?(service.circuit_breaker.stats, now) }.keys
        "The model for #{what.to_sentence} does not answer" if what.any?
      end

      # @return [Boolean] whether all models answer, as far as is known. Neither this nor .trouble: it is being tried.
      def quiet? = SERVICES.each_value.all? { it.circuit_breaker.closed? }

      # @param breaker [Hash] see HTM::CircuitBreaker#stats
      # @return [Boolean]
      def refuses?(breaker, now) = breaker[:state] == :open && breaker[:last_failure_time] + breaker[:reset_timeout] > now
    end
  end
end
