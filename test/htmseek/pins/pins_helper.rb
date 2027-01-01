# frozen_string_literal: true

# Characterization tests of code that is about to be moved or refactored.
# They pin what it does today, odd cases included.
require_relative "../test_helper"
require "securerandom"

# Small hand-made datasets and graphs
module PinWorld
  module_function

  # @param mentions [Hash{Integer => Array<Integer>}] memory => its entities
  # @param taggings [Hash{Integer => Array<Integer>}] memory => its tags
  # @param links [Hash{Integer => Integer}] proposition => its article
  def dataset(articles: [ 1, 2 ], propositions: [], entities: [], tags: [], mentions: {}, taggings: {}, links: {}, aliases: [], domain: Htmseek::Ward::DOMAIN)
    documents = articles.map { it.is_a?(Hash) ? it : HtmseekTestRows.article(it, "Article #{it}", date: Date.new(2020, 1, 1)) }
    rows = {
      documents:, pieces: HtmseekTestRows.pieces(documents), listings: [], memories: propositions.map { HtmseekTestRows.proposition(it, "Fact #{it}.") },
      entities:, aliases:, tags:, robots: [], relationships: [], robot_nodes: [],
      links: links.map { |from, to| { from_node_id: from, to_node_id: to } },
      mentions: mentions.flat_map { |node, ids| ids.map { { node_id: node, entity_id: it } } },
      taggings: taggings.flat_map { |node, ids| ids.map { { node_id: node, tag_id: it } } }
    }
    Htmseek::Dataset.new(rows, domain:)
  end

  def entity(id, name, type = "disease", into: nil) = { id:, name:, entity_type: type, merged_into_id: into }
  def tag(id, name, mesh: true) = { id:, name:, vocabulary: ("mesh" if mesh) }
end

# Rows in the test memory database, in a transaction that is rolled back and a
# namespace of its own, so that nothing else in the database matters
module PinDatabase
  include InTheCollection

  def in_memory
    HTM::Jobs::Runner.connect!
    @namespace = "pins-#{SecureRandom.hex(4)}"
    HTM.db.transaction(rollback: :always, savepoint: true) { yield }
  end

  def insert(table, **row) = HTM.db[table].insert(**row)

  # A memory that is the piece of a document
  def insert_article(content, **row)
    @collection_id ||= insert(:htmseek_collections, slug: @namespace, name: @namespace, domain: "general", namespace: @namespace, answers_namespace: "#{@namespace}/answers")
    document = insert(:htmseek_documents, collection_id: @collection_id, kind: "pins", key: content, title: content)
    version  = insert(:htmseek_versions, document_id: document, number: 1, text: content, digest: content, current: true, fetched_at: Time.now)
    insert_node(content, epistemic_status: "asserted", **row).tap { insert(:htmseek_pieces, version_id: version, node_id: it, position: 1) }
  end

  def insert_node(content, **row)
    insert(:nodes, content:, content_hash: Digest::SHA256.hexdigest("#{@namespace} #{content}"), occurred_at: Time.new(2024, 1, 1), namespace: @namespace, **row)
  end
end
