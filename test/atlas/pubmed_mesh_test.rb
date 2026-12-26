# frozen_string_literal: true

require_relative 'test_helper'
require 'webmock'

# Reading MeSH headings from PubMed records, without the network
class PubmedMeshTest < Minitest::Test
  include WebMock::API

  XML = <<~XML
    <PubmedArticleSet>
      <PubmedArticle><MedlineCitation>
        <PMID Version="1">1</PMID>
        <CommentsCorrectionsList><CommentsCorrections><PMID>99</PMID></CommentsCorrections></CommentsCorrectionsList>
        <MeshHeadingList>
          <MeshHeading><DescriptorName UI="D006801">Humans</DescriptorName></MeshHeading>
          <MeshHeading><DescriptorName UI="D004314">Down Syndrome</DescriptorName><QualifierName UI="Q000235">genetics</QualifierName></MeshHeading>
        </MeshHeadingList>
      </MedlineCitation></PubmedArticle>
      <PubmedArticle><MedlineCitation><PMID>2</PMID></MedlineCitation></PubmedArticle>
    </PubmedArticleSet>
  XML

  # Only for these tests: WebMock stops every other connection too
  def setup = WebMock.enable!

  def teardown
    WebMock.reset!
    WebMock.disable!
  end

  def test_parse_gives_the_heading_identifiers_of_each_article
    assert_equal({ '1' => %w[D006801 D004314], '2' => [] }, PubmedMesh.parse(XML))
  end

  def test_fetch_posts_the_pmids_and_nothing_about_the_user
    request = stub_request(:post, PubmedMesh::URL.to_s)
              .with(body: { 'db' => 'pubmed', 'retmode' => 'xml', 'id' => '1,2' }).to_return(body: XML)

    assert_equal XML, PubmedMesh.fetch(%w[1 2])
    assert_equal 1, WebMock::RequestRegistry.instance.times_executed(request)
  end

  def test_a_refused_request_is_one_of_the_errors_the_demo_reports
    stub_request(:post, PubmedMesh::URL.to_s).to_return(status: 429)

    assert_raises(*PubmedMesh::ERRORS) { PubmedMesh.fetch(%w[1]) }
  end
end

# Tagging stored articles, with the MeSH of the test database. Everything
# happens in a transaction that is rolled back.
class PubmedMeshTaggingTest < Minitest::Test
  MARK = { 'source' => 'pubmed_mesh_test' }.freeze

  def in_memory
    HTM::Jobs::Runner.connect!
    HTM.db.transaction(rollback: :always) do
      skip 'MeSH is not in pubmed_atlas_test' unless PubmedMesh.imported?
      @first, @second = %w[1 2].map do |pmid|
        id = HTM.db[:nodes].insert(content: "invented article #{pmid}", metadata: Sequel.pg_jsonb({ **MARK, 'pmid' => pmid }), occurred_at: Time.now)
        HTM::Models::Node[id]
      end
      yield
    end
  rescue Sequel::DatabaseConnectionError
    skip 'pubmed_atlas_test is not there'
  end

  def mesh_labels(node) = HTM::Models::VocabularyTerm.of('mesh').where(id: node.tags_dataset.select(:vocabulary_term_id)).select_map(:label)

  def test_a_tag_is_linked_to_its_term_and_stopped_headings_are_left_out
    in_memory do
      assert_equal 1, PubmedMesh.tag(@first, %w[D006801 D004314 D999999])
      assert_equal ['Down Syndrome'], mesh_labels(@first)
    end
  end

  def test_an_article_without_headings_stays_waiting_and_a_tagged_one_does_not
    in_memory do
      asked  = []
      reader = ->(pmids) { asked << pmids and PubmedMeshTest::XML }

      assert_equal [1], PubmedMesh.tag_all(PubmedMesh.untagged(MARK), reader:)
      assert_equal [%w[1 2]], asked
      assert_equal [@second.id], PubmedMesh.untagged(MARK).map(&:id)
    end
  end
end
