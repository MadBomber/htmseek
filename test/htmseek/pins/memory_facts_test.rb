# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Reader::Facts, PubmedMesh's tagging with a vocabulary of the test's own,
# and Memory and Dataset's ways of reading again
class MemoryFactsPinTest < Minitest::Test
  include PinDatabase

  Facts = Htmseek::Reader::Facts

  def test_surfaces_are_the_mentions_of_a_memory_the_surest_first
    in_memory do
      node = insert_node("n")
      one, two = %w[a b].map { insert(:entities, name: "#{it} #{@namespace}", entity_type: "gene", namespace: @namespace) }
      insert(:node_entities, node_id: node, entity_id: one, surface_text: "A", confidence: 0.1)
      insert(:node_entities, node_id: node, entity_id: two, surface_text: "B", confidence: 0.9)

      assert_equal [ [ "B", two ], [ "A", one ] ], Facts.surfaces(node)
    end
  end

  # A document whose text is the memory
  def held(node)
    @shelf ||= insert(:htmseek_collections, name: "Pins #{@namespace}", slug: "pins-#{@namespace}", domain: "general", namespace: @namespace, answers_namespace: "#{@namespace}-answers")
    document = insert(:htmseek_documents, collection_id: @shelf, kind: "bare", key: node.to_s, title: "n")
    version  = insert(:htmseek_versions, document_id: document, number: 1, text: "n", digest: node.to_s, current: true, fetched_at: Time.now)
    insert(:htmseek_pieces, version_id: version, position: 0, node_id: node)
  end

  def test_neighbours_are_the_articles_closest_in_meaning
    in_memory do
      near = { "{1:1}/2000" => true, "{1:1,2:0.1}/2000" => true, "{2:1}/2000" => true, "{1:1}/2000 " => false }.map.with_index do |(vector, article), i|
        insert_node("n#{i}", embedding: Sequel.cast(vector.strip, :sparsevec)).tap { |node| held(node) if article }
      end

      found = Facts.neighbours([ near[0] ])
      assert_equal near[1..2], found.keys
      assert_operator found[near[1]], :>, found[near[2]]
      assert_equal [ near[1] ], Facts.neighbours([ near[0] ], limit: 1).keys
    end
  end

  def test_terms_are_those_of_mesh_by_their_paths
    in_memory do
      path = "pins:#{@namespace}"
      insert(:vocabulary_terms, vocabulary: "mesh", external_id: @namespace, label: "Pinned", path:, extra_paths: Sequel.pg_array([ "a-b:c-d" ], :text))

      assert_equal({ path => { label: "Pinned", code: @namespace, synonyms: [], elsewhere: [ [ "a b", "c d" ] ] } }, Facts.terms([ path, "no:such" ]))
    end
  end

  def test_a_memory_that_is_not_there_or_of_another_namespace_says_nothing
    in_memory do
      assert_equal({}, Facts.memory(-1))
      assert_equal({}, Facts.memory(insert_node("elsewhere")))
      found = Facts.memory(insert_node("n", epistemic_status: "asserted", namespace: HTM::Namespace.home))

      assert_equal HTM::Epistemics::WORDS["asserted"], found[:known]
      assert_nil found[:model]
    end
  end

  # ── tagging with a vocabulary ──

  def vocabulary
    name = "v#{@namespace.delete('-')}"
    insert(:vocabulary_terms, vocabulary: name, external_id: "T1", label: "Eye", path: "#{name}:eye", names: Sequel.pg_array([ "eye" ], :text))
    name
  end

  def test_untagged_articles_get_the_headings_the_reader_gives
    in_memory do
      name = vocabulary
      mark = { "pins" => @namespace }
      ids  = %w[1 2].map { insert_node("m#{it}", namespace: HTM::Namespace.home, metadata: Sequel.pg_jsonb(mark.merge("pmid" => it))) }
      xml  = <<~XML
        <PubmedArticleSet><PubmedArticle><MedlineCitation><PMID>1</PMID><MeshHeadingList>
          <MeshHeading><DescriptorName UI="T1">Eye</DescriptorName></MeshHeading><MeshHeading><DescriptorName UI="NONE">x</DescriptorName></MeshHeading>
        </MeshHeadingList></MedlineCitation></PubmedArticle></PubmedArticleSet>
      XML

      assert PubmedMesh.imported?(name)
      refute PubmedMesh.imported?("#{name}-not")
      assert_equal ids, PubmedMesh.untagged(mark, name).map(&:id)
      asked = []
      assert_equal [ 1 ], PubmedMesh.tag_all(PubmedMesh.untagged(mark, name), name, reader: ->(pmids) { (asked << pmids) && xml })
      assert_equal [ %w[1 2] ], asked
      assert_equal [ ids.last ], PubmedMesh.untagged(mark, name).map(&:id)
    end
  end

  # ── reading again ──

  def test_every_instance_forgets_its_recalls
    cleared = []
    htm = ->(name) { Data.define(:long_term_memory).new(Object.new.tap { |one| one.define_singleton_method(:clear_cache!) { cleared << name } }) }
    was = Htmseek::Memory.instance_variable_get(:@instances)
    Htmseek::Memory.instance_variable_set(:@instances, { [ "A", "default" ] => htm.("A"), [ "B", "n" ] => htm.("B") })

    Htmseek::Memory.forget_recalls
    2.times { Htmseek::Memory.with("A", namespace: "default") { nil } }

    assert_equal %w[A], cleared, "each when it is used again, and once"
    Htmseek::Memory.with("B", namespace: "n") { nil }

    assert_equal %w[A B], cleared
  ensure
    Htmseek::Memory.instance_variable_set(:@instances, was)
  end

  # A shelf whose readings are these, one after the other
  def shelf(*reads)
    Htmseek::Dataset::Shelf.new("n", read: ->(_) { reads.shift.then { it.is_a?(Exception) ? raise(it) : it } })
  end

  def test_the_old_one_is_given_until_the_new_one_is_read
    shelf = shelf(:old, :new)

    assert_equal [ :old, :old ], [ shelf.current(1), shelf.current(1) ]
    Htmseek::Memory.stub(:forget_recalls, nil) do
      assert_equal :old, shelf.current(2)
      shelf.settle
    end
    assert_equal :new, shelf.current(2)
  end

  def test_a_reading_that_fails_keeps_the_old_one
    shelf = shelf(:old, RuntimeError.new("down"), :new)
    2.times { shelf.current(it) }
    shelf.settle

    assert_equal :old, shelf.current(0)
  end

  def test_reload_reads_at_once
    assert_equal :fresh, shelf(:fresh).reload!(1)
  end
end
