# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Dataset#index_articles, through Dataset.new
class DatasetPinTest < Minitest::Test
  include PinWorld

  def full
    { id: 1, content: "Knee\n\nAbstract.", occurred_at: Time.new(2021, 6, 7, 8),
      metadata: { "source" => "pubmed", "title" => "Knee", "pmid" => "5", "doi" => "d", "pmcid" => "c", "url" => "u", "journal" => "J", "authors" => [ "A" ],
                  "affiliations" => { "A" => "Here" }, "extra" => true } }
  end

  def bare = { id: 2, content: "  Only text. ", occurred_at: nil, metadata: { "source" => "pubmed" } }

  def data
    @data ||= PinWorld.dataset(
      articles: [ full, bare ], propositions: [ 11, 12 ], links: { 11 => 1, 12 => 1 },
      entities: [ entity(1, "a"), entity(2, "b", into: 1), entity(3, "c") ], mentions: { 1 => [ 2 ], 11 => [ 1, 3 ], 12 => [ 3 ] },
      tags: [ tag(1, "x"), tag(2, "y") ], taggings: { 1 => [ 2 ], 11 => [ 1, 2 ] }
    )
  end

  def test_an_article_with_all_there_is
    article = data.article(1)

    assert_equal({ id: 1, pmid: "5", title: "Knee", abstract: "Abstract.", date: Date.new(2021, 6, 7), journal: "J", authors: [ "A" ], doi: "d", pmcid: "c",
                   url: "u", entity_ids: [ 1, 3 ], tag_ids: [ 2, 1 ], proposition_ids: [ 11, 12 ], affiliations: { "A" => "Here" } }, article.to_h.except(:topic))
    assert_equal data.topics.index { it.article_ids.include?(1) }, article.topic
  end

  def test_an_article_with_nothing_but_its_text
    assert_equal({ id: 2, pmid: nil, title: "", abstract: "Only text.", date: nil, journal: nil, authors: [], doi: nil, pmcid: nil, url: nil, entity_ids: [],
                   tag_ids: [], proposition_ids: [], affiliations: {} }, data.article(2).to_h.except(:topic))
  end

  def test_articles_keep_the_order_of_the_rows_and_only_pubmed_memories_are_articles
    assert_equal [ 1, 2 ], data.articles.map(&:id)
    assert_nil data.article(11)
  end
end
