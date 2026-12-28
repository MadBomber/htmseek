# frozen_string_literal: true

# For the tests of lib/htmseek and its endpoints. They need no model. The database
# is filled with the fixture, see test/fixtures/memory/README.md.
require_relative "../test_helper"
require "rack/test"

# Requests as HTMseek's page makes them. Rack::Test's words, on the whole application.
module HtmseekRequests
  include Rack::Test::Methods

  def app = Rails.application

  # @return [Collection] the fixture's
  def collection = Collection.first(slug: MemoryFixture::SLUG)

  # @param path [String] such as "/api/names"
  # @return [String] where the collection has it
  def at(path) = "/c/#{collection.slug}#{path}"

  # What the collection answers from, until its memory changes
  #
  # @param dataset [Htmseek::Dataset]
  def shelve(dataset) = Htmseek::Dataset.shelves[collection].keep(dataset, collection.revision)

  # The next test reads the memory itself
  def forget_shelves = Htmseek::Dataset.shelves.clear

  # Most endpoints of Ask and all of Memory are for who has an account
  def sign_in
    Rails.cache.clear # where failed and repeated logins are counted
    User.find_or_create_by!(email_address: "htmseek@example.org") { it.password = "long enough" }
    post "/session", email_address: "htmseek@example.org", password: "long enough"
  end
end

# Runs each test of a class within the fixture's collection, as a job does: with
# its namespace and the names and relations of its domain
module InTheCollection
  def run = Collection.first(slug: MemoryFixture::SLUG).within { super }
end

# A small world: two articles, three propositions, three entities (one merged away), three tags
module HtmseekTestRows
  module_function

  # A document, whose text is the memory with the same number unless there are other pieces
  #
  # @param facets [Hash] and authors:, where: { name => places }
  def article(id, title, date: Date.new(2024, 3, id), authors: [ "Ann Lee", "Bo Chen" ], where: {}, text: "Abstract of #{title}.", **facets)
    { id:, kind: "pubmed", key: id.to_s, title:, text:, address: "https://pubmed.ncbi.nlm.nih.gov/#{id}/", date:, facets: { "pmid" => id.to_s, "journal" => "Blood", **facets.transform_keys(&:to_s) },
      details: { "people" => authors.map { { "name" => it, "places" => Array(where[it]) } } } }
  end

  # The memories of documents: one each, with the same number
  def pieces(documents) = documents.map { { node_id: it[:id], document_id: it[:id], position: 0 } }

  def proposition(id, text) = { id:, content: text }

  def rows(**changes)
    documents = changes[:documents] || [ article(1, "Trisomy and leukemia"), article(2, "Trisomy and exercise", date: Date.new(2020, 1, 2)) ]
    {
      documents:, pieces: pieces(documents), listings: [],
      memories: [ proposition(11, "Cytarabine treats leukemia."), proposition(12, "GATA1 variants cause leukemia."),
                 proposition(21, "Exercise improves strength.") ],
      entities: [ { id: 1, name: "leukemia", entity_type: "disease", merged_into_id: nil },
                 { id: 2, name: "cytarabine", entity_type: "chemical", merged_into_id: nil },
                 { id: 3, name: "GATA1", entity_type: "gene", merged_into_id: nil },
                 { id: 4, name: "leukaemia", entity_type: "disease", merged_into_id: 1 } ],
      aliases: [ { entity_id: 1, alias: "blood cancer" } ],
      tags: [ { id: 1, name: "diseases:neoplasms:leukemia", vocabulary: "mesh" }, { id: 2, name: "health:exercise", vocabulary: nil },
             { id: 3, name: "diseases:down-syndrome", vocabulary: "mesh" } ],
      robots: [ { id: 1, name: "Reader" } ],
      links: [ { from_node_id: 11, to_node_id: 1 }, { from_node_id: 12, to_node_id: 1 }, { from_node_id: 21, to_node_id: 2 } ],
      mentions: [ { node_id: 1, entity_id: 1 }, { node_id: 11, entity_id: 2 }, { node_id: 11, entity_id: 4 }, { node_id: 12, entity_id: 3 },
                 { node_id: 12, entity_id: 1 } ],
      taggings: [ { node_id: 1, tag_id: 1 }, { node_id: 1, tag_id: 3 }, { node_id: 2, tag_id: 3 }, { node_id: 2, tag_id: 2 }, { node_id: 21, tag_id: 2 } ],
      relationships: [ { source_id: 1, target_id: 2, origin: "embedding_similarity", weight: 0.8 } ],
      robot_nodes: [ { robot_id: 1, node_id: 1 } ]
    }.merge(changes)
  end

  # @return [Htmseek::Dataset]
  def dataset(domain: Htmseek::Biomedical::DOMAIN, **) = Htmseek::Dataset.new(rows(**), domain:)
end
