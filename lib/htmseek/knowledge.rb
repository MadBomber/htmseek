# frozen_string_literal: true

require "forwardable"
require_relative "knowledge/analysis"
require_relative "knowledge/cooccurrence"
require_relative "knowledge/corpus"
require_relative "knowledge/drawing"
require_relative "knowledge/extractor"
require_relative "knowledge/graph"
require_relative "knowledge/leads"
require_relative "knowledge/matrix"
require_relative "knowledge/network"
require_relative "knowledge/readings"
require_relative "knowledge/relations"
require_relative "knowledge/rules"
require_relative "knowledge/seriation"

module Htmseek
  # The knowledge graph: how the entities of the corpus relate, with evidence.
  #
  # Typed relations are read from the wording of each proposition by rules (see
  # Rules and Extractor), not a model, and kept only when HTM's active domain
  # profile allows the two entity types to join by that predicate. Everything
  # else is an untyped "mentioned together" relation, weighted by nPMI over
  # articles (Cooccurrence). On top of both sit communities, bridge entities and
  # Swanson ABC "gaps" — leads, not findings (Analysis).
  #
  # Built once per Dataset and cached on the dataset's identity; when
  # Dataset.current is replaced the next read rebuilds.
  module Knowledge
    # nPMI at or above this makes an untyped edge count as a real tie for the
    # structure (communities, bridges) and for the main graph's default view.
    STRONG_NPMI = 0.35

    # How the typed triples were made, shown in the view.
    METHOD_NOTE = "Typed relations are read from the wording by rules, no model. " \
                  "Each is kept only when the domain profile allows the two types to join."

    @cache = {}
    @guard = Mutex.new

    module_function

    # The graph for a dataset, built once and kept.
    #
    # @param dataset [Htmseek::Dataset]
    # @return [Htmseek::Knowledge::Graph]
    def for(dataset)
      key = dataset.object_id
      @guard.synchronize do
        @cache.clear unless @cache.key?(key) # only the current dataset is kept
        @cache[key] ||= Graph.build(dataset)
      end
    end
  end
end
