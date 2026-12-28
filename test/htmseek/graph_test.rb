# frozen_string_literal: true

require_relative "test_helper"

# Turning an HTM database's rows into a graph page, without a database
class HtmseekGraphTest < Minitest::Test
  ARTICLE = { id: 7, kind: "pubmed", key: "70", title: "Trisomy", text: "Trisomy\n\nAn abstract.", address: "https://example.org/70", date: Date.new(2026, 12, 3),
              facets: { "pmid" => "70" }, details: { "people" => [ { "name" => "Ann Lee" }, { "name" => "Bo Li" } ] } }.freeze

  def rows(**changes)
    {
      documents: [ ARTICLE ], pieces: [ { node_id: 1, document_id: 7, position: 0 } ], listings: [], memories: [ { id: 2, content: "A fact" } ],
      entities: [ { id: 1, name: "DS", entity_type: "disease", merged_into_id: 2 },
                 { id: 2, name: "Down syndrome", entity_type: "disease", merged_into_id: nil } ],
      aliases: [ { entity_id: 2, alias: "T21" } ],
      tags: [ { id: 1, name: "health:genetics" } ],
      robots: [ { id: 1, name: "Reader" } ],
      links: [ { from_node_id: 2, to_node_id: 1 } ],
      mentions: [ { node_id: 1, entity_id: 1 }, { node_id: 1, entity_id: 2 } ],
      taggings: [ { node_id: 2, tag_id: 1 }, { node_id: 99, tag_id: 1 } ],
      relationships: [ relationship(1, 2, 0.8), relationship(2, 1, 0.8996), relationship(1, 2, 0.3, "entity_cooccurrence") ],
      robot_nodes: [ { robot_id: 1, node_id: 1 } ]
    }.merge(changes)
  end

  def relationship(source_id, target_id, weight, origin = "embedding_similarity") = { source_id:, target_id:, weight:, origin: }

  def graph = @graph ||= Htmseek::Graph.build(rows)

  def ends(layer) = graph[:layers][layer].each_slice(2).map { |pair| pair.map { graph[:points][it][:label] } }

  def test_every_kind_of_row_is_a_point_and_a_merged_entity_is_not
    kinds = graph[:points].map { it[:kind] }

    assert_equal %w[proposition tag entity article robot], kinds
  end

  def test_an_article_has_its_abstract_without_the_title
    article = graph[:points].find { it[:kind] == "article" }

    assert_equal [ 7, "Trisomy", "An abstract.", "2026-12-03", "https://example.org/70" ], article.values_at(:id, :label, :text, :date, :url)
    assert_equal({ "PubMed number" => "70", "Authors" => "Ann Lee, Bo Li" }, article[:facts].to_h.slice("PubMed number", "Authors"))
  end

  def test_an_entity_has_its_aliases
    assert_equal %w[T21], graph[:points].find { it[:kind] == "entity" }[:aliases]
  end

  def test_lines_join_the_points_of_their_rows
    assert_equal [ [ "A fact", "Trisomy" ] ], ends(:derived)
    assert_equal [ %w[Reader Trisomy] ], ends(:robot)
  end

  def test_mentions_of_a_merged_entity_are_one_line_to_the_entity_it_went_into
    assert_equal [ [ "Trisomy", "Down syndrome" ] ], ends(:mentions)
  end

  def test_a_line_to_a_missing_point_is_left_out
    assert_equal [ [ "A fact", "health:genetics" ] ], ends(:tagged)
  end

  def test_both_directions_of_a_relationship_are_one_line_with_the_higher_weight_rounded_down
    assert_equal 1, ends(:similar).size
    assert_equal [ 0.899 ], graph[:weights]
    assert_equal 1, ends(:shared).size
  end

  def test_similar_lines_are_strongest_first
    memories = [ 1, 2, 3 ].map { { id: it, content: it.to_s } }
    built    = Htmseek::Graph.build(rows(documents: [], pieces: [], memories:, relationships: [ relationship(1, 2, 0.7), relationship(2, 3, 0.9) ]))

    assert_equal [ 0.9, 0.7 ], built[:weights]
    assert_equal [ 1, 2, 0, 1 ], built[:layers][:similar]
  end

  def test_survivor_follows_merges_and_stops_at_a_loop
    assert_equal 3, Htmseek::Graph.survivor(1, { 1 => 2, 2 => 3 })
    assert_includes [ 1, 2 ], Htmseek::Graph.survivor(1, { 1 => 2, 2 => 1 })
  end

  def test_keys_name_the_points_a_row_joins
    assert_equal [ [ [ :memory, 1 ], [ :tag, 2 ] ] ], Htmseek::Graph.keys([ { node_id: 1, tag_id: 2 } ], %i[memory node_id], %i[tag tag_id])
  end

  def test_a_point_without_a_name_is_labelled_with_nothing
    assert_equal({ key: [ :robot, 1 ], kind: "robot", label: "" }, Htmseek::Graph.robot_point({ id: 1, name: nil }))
  end

  # Two documents with one text have one memory
  def test_what_is_joined_to_a_memory_is_joined_to_every_document_with_it
    same  = { node_id: 1, document_id: 8, position: 0 }
    built = Htmseek::Graph.build(rows(documents: [ ARTICLE, ARTICLE.merge(id: 8, title: "Again") ], pieces: [ { node_id: 1, document_id: 7, position: 0 }, same ]))
    names = built[:points].map { it[:label] }

    assert_equal [ [ "A fact", "Trisomy" ], [ "A fact", "Again" ] ], built[:layers][:derived].map { names[it] }.each_slice(2).to_a
  end

  def test_the_pieces_of_a_document_are_one_point_and_not_like_themselves
    pieces = [ 1, 3 ].each_with_index.map { |node_id, position| { node_id:, document_id: 7, position: } }
    built  = Htmseek::Graph.build(rows(pieces:, relationships: [ relationship(1, 3, 0.9) ], mentions: [ 1, 3 ].map { { node_id: it, entity_id: 2 } }))

    assert_equal 1, built[:points].count { it[:kind] == "article" }
    assert_empty built[:layers][:similar]
    assert_equal 2, built[:layers][:mentions].size, "one line"
  end

  def test_a_tag_says_which_vocabulary_it_is_of
    assert_equal [ "plants", nil ], [ "plants", nil ].map { |vocabulary| Htmseek::Graph.tag_point({ id: 1, name: "a", vocabulary: })[:vocabulary] }
  end

  def test_data_cannot_end_the_script_element
    page = Htmseek::Graph.page({ label: '</script>\\0' }, "<script>#{Htmseek::Graph::PLACEHOLDER}</script>")

    assert_equal 1, page.scan("</script>").size
    assert_equal({ "label" => '</script>\\0' }, JSON.parse(page[%r{<script>(.*)</script>}, 1]))
  end

  def test_the_template_has_the_placeholder_once
    assert_equal 1, File.read(Htmseek::Graph::TEMPLATE).scan(Htmseek::Graph::PLACEHOLDER).size
  end
end
