# frozen_string_literal: true

require "json"

module Htmseek
  # Where a memory came from, as its metadata says. What came from PubMed is an
  # article; the propositions that HTM took out of one do not say where from.
  module Origin
    # What PubmedFeed writes into the metadata of every article
    PUBMED = { "source" => "pubmed" }.freeze

    module_function

    # @param row [Hash] a memory, with its metadata:
    def pubmed?(row) = row[:metadata].to_h.slice(*PUBMED.keys) == PUBMED

    # @param nodes [Sequel::Dataset] of memories
    # @param facts [Hash] what the metadata has to say besides, such as pmid:
    # @return [Sequel::Dataset] those from PubMed
    def pubmed(nodes, **facts) = nodes.where(Sequel.lit("metadata @> ?::jsonb", JSON.generate(PUBMED.merge(facts.transform_keys(&:to_s)))))
  end
end
