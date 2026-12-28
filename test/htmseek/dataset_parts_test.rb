# frozen_string_literal: true

require_relative "test_helper"

# What Htmseek::Dataset is put together from
class HtmseekDatasetPartsTest < Minitest::Test
  Links    = Htmseek::Dataset::Links
  Indexing = Htmseek::Dataset::Indexing

  def rows(**) = HtmseekTestRows.rows(**)
  def links(rows = self.rows) = Links.new(rows, Htmseek::Graph.merges(rows[:entities]))

  # ── links ──
  def test_a_proposition_belongs_to_its_article_and_only_to_an_article
    more = rows[:links] + [ { from_node_id: 30, to_node_id: 11 }, { from_node_id: 11, to_node_id: 2 } ]

    assert_equal({ 1 => 1, 2 => 2, 11 => 1, 12 => 1, 21 => 2 }, links(rows(links: more)).owners)
  end

  def test_what_each_memory_and_article_names
    assert_equal({ 1 => [ 1 ], 11 => [ 2, 1 ], 12 => [ 3, 1 ] }, links.entities_of_memories)
    assert_equal({ 1 => [ 1, 2, 3 ] }, links.entities_of_articles)
    assert_equal({ 1 => [ 1, 11, 12 ], 2 => [ 11 ], 3 => [ 12 ] }, links.memories_of_entities)
  end

  def test_tags_of_articles_and_memories_of_tags
    assert_equal({ 1 => [ 1, 3 ], 2 => [ 3, 2 ] }, links.tags_of_articles)
    assert_equal({ 1 => [ 1 ], 3 => [ 1, 2 ], 2 => [ 2, 21 ] }, links.memories_of_tags)
  end

  def test_articles_of_memories_are_distinct_and_strangers_have_none
    assert_equal [ 1, 2 ], links.articles_of([ 11, 12, 21, 99 ])
  end

  def test_only_memories_from_pubmed_are_articles
    assert Links.article?({ metadata: { "source" => "pubmed" } })
    refute Links.article?({ metadata: nil })
  end

  def test_grouped_keeps_distinct_values
    assert_equal({ 1 => %i[a b], 2 => %i[a] }, Links.grouped([ [ 1, :a ], [ 1, :b ], [ 2, :a ], [ 1, :a ] ]))
  end

  # ── records ──
  def test_identifiers_an_article_lacks_are_nil
    assert_equal({ pmid: "5", doi: nil, pmcid: nil, url: "u" }, Indexing.identifiers({ "url" => "u", "pmid" => "5", "journal" => "J" }))
  end

  def test_the_fields_in_an_articles_own_row
    text = Indexing.text({ id: 3, content: "Knee\n\nAbstract.", occurred_at: nil, metadata: { "title" => "Knee" } })

    assert_equal [ 3, "Knee", "Abstract.", nil, [], {} ], text.values_at(:id, :title, :abstract, :date, :authors, :affiliations)
  end

  def test_other_names_go_to_the_entity_that_was_merged_into
    assert_equal({ 1 => [ "blood cancer", "AML" ] },
                 Indexing.aliases([ { entity_id: 1, alias: "blood cancer" }, { entity_id: 4, alias: "AML" }, { entity_id: 4, alias: "AML" } ], { 4 => 1 }))
  end

  def test_the_topic_of_an_article_and_not_of_an_entity_with_its_id
    graph = { points: [ { id: 1, kind: "article" }, { id: 1, kind: "entity" }, { id: 2, kind: "article" } ], membership: [ 3, 4, -1 ] }

    assert_equal({ 1 => 3, 2 => -1 }, Indexing.topic_of_articles(graph))
  end

  def test_a_proposition_of_no_article_is_left_out
    found = Indexing.propositions(rows[:memories] + [ HtmseekTestRows.proposition(30, "Alone.") ], links)

    assert_equal [ 11, 12, 21 ], found.keys
    assert_equal [ 2, 1 ], found[11].entity_ids
  end

  def test_topics_have_their_position_as_id
    article = Data.define(:id, :topic)
    found   = Indexing.topics([ { name: "a" }, { name: "b" } ], { 1 => article.new(1, 1), 2 => article.new(2, -1) })

    assert_equal [ [ 0, "a", [] ], [ 1, "b", [ 1 ] ] ], found.map { it.to_h.values }
  end
end
