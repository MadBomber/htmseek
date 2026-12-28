# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Graph.rows and .build
class GraphPinTest < Minitest::Test
  include PinDatabase

  def rows
    {
      memories: [ { id: 10, content: "Knee\n\nAbstract.", occurred_at: nil, metadata: { "source" => "pubmed", "title" => "Knee", "pmid" => "5", "url" => "u", "x" => 1 } },
                 { id: 11, content: "Untitled first line \nmore", occurred_at: Time.new(2020, 2, 3), metadata: { "source" => "pubmed" } },
                 { id: 12, content: "A fact", occurred_at: nil, metadata: nil } ],
      entities: [ { id: 1, name: "old", entity_type: "gene", merged_into_id: 2 }, { id: 2, name: "new", entity_type: "gene", merged_into_id: nil } ],
      aliases: [ { entity_id: 2, alias: "n" }, { entity_id: 1, alias: "o" } ],
      tags: [ { id: 3, name: "a:b", vocabulary_term_id: 8 } ],
      robots: [ { id: 4, name: nil } ],
      links: [ { from_node_id: 12, to_node_id: 10 }, { from_node_id: 12, to_node_id: 10 } ],
      mentions: [ { node_id: 12, entity_id: 1 }, { node_id: 12, entity_id: 2 } ],
      taggings: [ { node_id: 10, tag_id: 3 } ],
      relationships: [ { source_id: 10, target_id: 11, origin: "embedding_similarity", weight: 0.5 },
                      { source_id: 10, target_id: 11, origin: "entity_cooccurrence", weight: 0.2 },
                      { source_id: 10, target_id: 11, origin: "something_else", weight: 0.9 },
                      { source_id: 10, target_id: 99, origin: "embedding_similarity", weight: 0.9 } ],
      robot_nodes: [ { robot_id: 4, node_id: 10 } ]
    }
  end

  def test_the_whole_graph
    assert_equal(
      { points: [ { id: 12, kind: "proposition", label: "A fact" },
                 { id: 3, kind: "tag", label: "a:b", mesh: true },
                 { id: 2, kind: "entity", label: "new", type: "gene", aliases: [ "n" ] },
                 { id: 10, kind: "article", label: "Knee", text: "Abstract.", date: nil, url: "u", pmid: "5" },
                 { id: 11, kind: "article", label: "Untitled first line", text: "Untitled first line \nmore", date: "2020-02-03" },
                 { id: 4, kind: "robot", label: "" } ],
        layers: { derived: [ 0, 3 ], mentions: [ 0, 2 ], tagged: [ 3, 1 ], shared: [ 3, 4 ], similar: [ 3, 4 ], robot: [ 5, 3 ] },
        weights: [ 0.5 ] },
      Htmseek::Graph.build(rows)
    )
  end

  def test_the_graph_of_nothing
    empty = rows.transform_values { [] }

    assert_equal({ points: [], layers: { derived: [], mentions: [], tagged: [], shared: [], similar: [], robot: [] }, weights: [] }, Htmseek::Graph.build(empty))
  end

  # ── rows from a database ──

  def seed
    @kept    = insert_node("kept", metadata: Sequel.pg_jsonb({ "source" => "pubmed" }))
    @deleted = insert_node("deleted", deleted_at: Time.now)
    @foreign = insert_node("foreign", namespace: "#{@namespace}-other")
    @entity  = insert(:entities, name: "e #{@namespace}", entity_type: "gene", namespace: @namespace)
    @tag     = insert(:tags, name: "t-#{@namespace}", namespace: @namespace)
    @dropped = insert(:tags, name: "d-#{@namespace}", namespace: @namespace, deleted_at: Time.now)
    @alias   = insert(:entity_aliases, entity_id: @entity, alias: "a #{@namespace}")
    @robots  = [ "reader #{@namespace}", "Atlas #{@namespace}", "htm-robots:#{@namespace}" ].map { insert(:robots, name: it) }
    insert(:node_links, from_node_id: @kept, to_node_id: @deleted, kind: "derived_from")
    insert(:node_entities, node_id: @kept, entity_id: @entity, surface_text: "e")
    insert(:node_tags, node_id: @kept, tag_id: @tag)
    insert(:node_tags, node_id: @deleted, tag_id: @tag, deleted_at: Time.now)
    insert(:node_relationships, source_id: @kept, target_id: @deleted, rel_type: "similar", origin: "embedding_similarity", weight: 0.5)
    insert(:robot_nodes, robot_id: @robots.first, node_id: @kept)
    insert(:robot_nodes, robot_id: @robots.first, node_id: @deleted, deleted_at: Time.now)
  end

  def test_rows_of_one_namespace_without_what_was_deleted
    in_memory do
      seed
      found = Htmseek::Graph.rows(HTM.db, namespace: @namespace)

      assert_equal %i[memories entities aliases tags robots links mentions taggings relationships robot_nodes], found.keys
      assert_equal [ { id: @kept, content: "kept", metadata: { "source" => "pubmed" }, occurred_at: Time.new(2024, 1, 1) } ],
                   found[:memories].map { it.merge(metadata: it[:metadata].to_h) }
      assert_equal [ { id: @entity, name: "e #{@namespace}", entity_type: "gene", merged_into_id: nil } ], found[:entities]
      assert_equal [ { id: @tag, name: "t-#{@namespace}", vocabulary_term_id: nil } ], found[:tags]
      assert_includes found[:aliases], { entity_id: @entity, alias: "a #{@namespace}" }
      assert_includes found[:links], { from_node_id: @kept, to_node_id: @deleted }
      assert_includes found[:mentions], { node_id: @kept, entity_id: @entity }
      assert_includes found[:taggings], { node_id: @kept, tag_id: @tag }
      refute_includes found[:taggings], { node_id: @deleted, tag_id: @tag }
      assert_includes found[:relationships], { source_id: @kept, target_id: @deleted, origin: "embedding_similarity", weight: 0.5 }
      assert_equal [ @robots.first ], found[:robots].map { it[:id] } & @robots
      assert_includes found[:robot_nodes], { robot_id: @robots.first, node_id: @kept }
      refute_includes found[:robot_nodes], { robot_id: @robots.first, node_id: @deleted }
    end
  end
end
