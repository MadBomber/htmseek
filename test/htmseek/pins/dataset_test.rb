# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Dataset#index_articles, through Dataset.new
class DatasetPinTest < Minitest::Test
  include PinWorld

  def full
    { id: 1, kind: "catalogue", key: "5", title: "Knee", text: "Knee\n\nAbstract.", address: "u", date: Date.new(2021, 6, 7),
      facets: { "isbn" => "5", "year" => 1998, "keywords" => [ "c" ], "room" => "J" }, details: { "people" => [ { "name" => "A", "places" => [ "Here" ] } ], "extra" => true } }
  end

  def bare = { id: 2, kind: "bare", key: "2", title: "", text: "  Only text. ", address: nil, date: nil, facets: nil, details: nil }

  def data
    @data ||= PinWorld.dataset(
      articles: [ full, bare ], propositions: [ 11, 12 ], links: { 11 => 1, 12 => 1 },
      entities: [ entity(1, "a"), entity(2, "b", into: 1), entity(3, "c") ], mentions: { 1 => [ 2 ], 11 => [ 1, 3 ], 12 => [ 3 ] },
      tags: [ tag(1, "x"), tag(2, "y") ], taggings: { 1 => [ 2 ], 11 => [ 1, 2 ] }
    )
  end

  def test_an_article_with_all_there_is
    article = data.article(1)

    assert_equal({ id: 1, kind: "catalogue", key: "5", title: "Knee", abstract: "Abstract.", date: Date.new(2021, 6, 7), url: "u", venue: "J",
                   people: [ Htmseek::Person.new(name: "A", places: [ "Here" ]) ], node_ids: [ 1 ], entity_ids: [ 1, 3 ], tag_ids: [ 2, 1 ], proposition_ids: [ 11, 12 ] },
                 article.to_h.except(:topic, :facets))
    assert_equal({ "isbn" => "5", "year" => 1998, "keywords" => [ "c" ], "room" => "J", "authors" => [ "A" ] }, article.facets.slice("isbn", "year", "keywords", "room", "authors"))
    assert_equal data.topics.index { it.article_ids.include?(1) }, article.topic
  end

  def test_an_article_with_nothing_but_its_text
    assert_equal({ id: 2, kind: "bare", key: "2", title: "", abstract: "Only text.", date: nil, url: nil, facets: {}, venue: nil, people: [], node_ids: [ 2 ], entity_ids: [],
                   tag_ids: [], proposition_ids: [] }, data.article(2).to_h.except(:topic))
  end

  def test_articles_keep_the_order_of_the_rows_and_a_proposition_is_no_article
    assert_equal [ 1, 2 ], data.articles.map(&:id)
    assert_nil data.article(11)
  end
end
