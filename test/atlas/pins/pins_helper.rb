# frozen_string_literal: true

# Characterization tests of code that is about to be moved or refactored.
# They pin what it does today, odd cases included.
require_relative '../test_helper'
require 'securerandom'

# Small hand-made datasets and graphs
module PinWorld
  module_function

  # @param mentions [Hash{Integer => Array<Integer>}] memory => its entities
  # @param taggings [Hash{Integer => Array<Integer>}] memory => its tags
  # @param links [Hash{Integer => Integer}] proposition => its article
  def dataset(articles: [1, 2], propositions: [], entities: [], tags: [], mentions: {}, taggings: {}, links: {}, aliases: [])
    Atlas::Dataset.new(
      memories: articles.map { it.is_a?(Hash) ? it : AtlasTestRows.article(it, "Article #{it}", occurred_at: Time.new(2020, 1, 1)) } +
                propositions.map { AtlasTestRows.proposition(it, "Fact #{it}.") },
      entities:, aliases:, tags:, robots: [], relationships: [], robot_nodes: [],
      links: links.map { |from, to| { from_node_id: from, to_node_id: to } },
      mentions: mentions.flat_map { |node, ids| ids.map { { node_id: node, entity_id: it } } },
      taggings: taggings.flat_map { |node, ids| ids.map { { node_id: node, tag_id: it } } }
    )
  end

  def entity(id, name, type = 'disease', into: nil) = { id:, name:, entity_type: type, merged_into_id: into }
  def tag(id, name, mesh: true) = { id:, name:, vocabulary_term_id: (id if mesh) }
end

# Rows in the test memory database, in a transaction that is rolled back and a
# namespace of its own, so that nothing else in the database matters
module PinDatabase
  def in_memory
    HTM::SequelConfig.establish_connection! unless HTM::SequelConfig.db
    @namespace = "pins-#{SecureRandom.hex(4)}"
    HTM.db.transaction(rollback: :always, savepoint: true) { yield }
  end

  def insert(table, **row) = HTM.db[table].insert(**row)

  def insert_node(content, **row)
    insert(:nodes, content:, content_hash: Digest::SHA256.hexdigest("#{@namespace} #{content}"), occurred_at: Time.new(2024, 1, 1), namespace: @namespace, **row)
  end
end
