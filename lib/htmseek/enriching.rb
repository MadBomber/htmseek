# frozen_string_literal: true

require_relative "enriching/gift"
require_relative "enriching/work"
require_relative "enriching/asking"
require_relative "enriching/batch"

module Htmseek
  # What the enrichers of the plugins do in a collection. An enricher only
  # answers: which documents still need it, when it is asked again and what is
  # written down is decided here, from the table of the enrichments.
  module Enriching
    module_function

    # @param collection [::Collection]
    # @return [Array<Work>] of the enrichers that run there
    def all(collection) = Htmseek.registry.enrichers_for(**collection.ground).map { |enricher, reason| Work.new(collection, enricher, reason) }

    # @param collection [::Collection]
    # @param name [String] of an enricher
    # @return [Work, nil] nil when it does not run there, or not any more
    def find(collection, name) = all(collection).find { it.about.name == name }
  end
end
