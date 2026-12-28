# frozen_string_literal: true

require_relative "pins/pins_helper"

# The one place that knows how a memory says that it came from PubMed
class HtmseekOriginTest < Minitest::Test
  include PinDatabase

  Origin = Htmseek::Origin

  def test_only_memories_from_pubmed_are_articles
    assert Origin.pubmed?({ metadata: { "source" => "pubmed", "pmid" => "5" } })
    refute Origin.pubmed?({ metadata: { "source" => "atlas_crew" } })
    refute Origin.pubmed?({ metadata: {} })
    refute Origin.pubmed?({ metadata: nil })
  end

  def test_the_database_finds_the_same_ones
    in_memory do
      five, six = %w[5 6].map { |pmid| insert_node("n#{pmid}", metadata: Sequel.pg_jsonb({ "source" => "pubmed", "pmid" => pmid })) }
      insert_node("other", metadata: Sequel.pg_jsonb({ "source" => "atlas_crew", "pmid" => "5" }))
      nodes = HTM.db[:nodes].where(namespace: @namespace)

      assert_equal [ five, six ], Origin.pubmed(nodes).order(:id).select_map(:id)
      assert_equal [ five ], Origin.pubmed(nodes, pmid: "5").select_map(:id)
    end
  end

  def test_an_article_of_the_feed_says_where_it_is_from
    article = Htmseek::Pubmed::Feed::Article.new(pmid: "5", title: "Knee", abstract: "", journal: nil, date: nil, authors: [], doi: nil, pmcid: nil)

    document = article.document
    metadata = Htmseek::Memory::Draft.new(::Document.new(kind: "pubmed", key: article.pmid, title: document.title, address: document.address), nil).legacy

    assert Origin.pubmed?({ metadata: })
  end
end
