# frozen_string_literal: true

require_relative "test_helper"
require "open3"

class ManifestTest < Minitest::Test
  Place = Data.define(:slug, :name, :domain, :public, :answers_namespace, :ground)

  def manifest(domain: "general", kinds: %w[shelf])
    Htmseek::Manifest.new(Place.new(slug: "x", name: "X", domain:, public: true, answers_namespace: "x/answers", ground: { domain:, kinds: })).to_h
  end

  def test_what_belongs_to_the_kinds_of_the_collection_is_in_it
    assert_includes manifest[:facets].map { it[:key] }, "room"
    refute_includes manifest(kinds: %w[pubmed])[:facets].map { it[:key] }, "room"
    assert_equal [ "shelf.place" ], manifest[:views][:drawer].map { it[:id] }.grep(/shelf/)
  end

  # The pages say "abstract" only where all sources do
  def test_the_words_are_those_of_the_domain_and_the_sources
    assert_equal [ "abstract", "PubMed" ], manifest(kinds: %w[pubmed])[:wording].values_at(:text, :corpus)
    assert_equal [ "document", nil ], manifest(kinds: %w[pubmed shelf])[:wording].values_at(:text, :corpus)
    assert_equal "genes, diseases and drugs", manifest(domain: "biomedical")[:wording][:mentions]
  end

  def test_a_view_says_what_it_replaces
    assert_equal({ "authors.names" => "people", "shelf.place" => nil }, manifest[:views][:drawer].to_h { it.values_at(:id, :replaces) }.slice("authors.names", "shelf.place"))
  end

  def test_a_domain_that_is_gone_is_read_as_the_general_one
    assert_equal manifest[:wording], manifest(domain: "gone")[:wording]
  end

  def test_it_survives_json
    assert_equal manifest.keys.map(&:to_s), JSON.parse(JSON.generate(manifest)).keys
  end

  def test_the_scripts_ask_the_collection
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", File.join(__dir__, "api_test.mjs"))

    assert_predicate status, :success?, output
  end
end
