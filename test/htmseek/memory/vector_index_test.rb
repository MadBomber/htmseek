# frozen_string_literal: true

require_relative "../pins/pins_helper"
require_relative "../../support/blind_index"

# The index of the vectors may find nothing at all while everything is there
class VectorIndexTest < Minitest::Test
  include PinDatabase
  include BlindIndex

  VectorIndex = Htmseek::Memory::VectorIndex

  # In an index that is built anew, as other tests may have torn the graph of the one that is there
  def memories(count)
    in_memory do
      ids = Array.new(count) { insert_node("v#{it}", embedding: "{1:0.5,#{it + 2}:0.5}/2000") }
      HTM.db.run("REINDEX INDEX idx_nodes_embedding")
      yield ids
    end
  end

  def setting(name) = HTM.db.fetch("SHOW #{name}").single_value

  def test_an_index_that_finds_what_is_there_is_trusted
    memories(8) { |ids| assert VectorIndex.sees?(ids) }
  end

  def test_one_that_finds_less_than_is_there_is_not
    memories(8) { |ids| with_blind_index { refute VectorIndex.sees?(ids) } }
  end

  # A few that are near each other and cut off from the rest, as the pieces of one document
  def test_who_wants_more_than_it_finds_is_told
    memories(30) do |ids|
      with_blind_index(finds: 10) do
        assert VectorIndex.sees?(ids.first(1), wanted: 5)
        refute VectorIndex.sees?(ids.first(1), wanted: 30)
      end
    end
  end

  # A look has up to eighty batches
  def test_the_log_is_told_once_in_a_while
    said = []
    HTM.logger.stub(:warn, ->(words) { said << words }) do
      VectorIndex.instance_variable_set(:@told, nil)
      [ 0, 10, VectorIndex::QUIET - 1, VectorIndex::QUIET, VectorIndex::QUIET + 5 ].each { VectorIndex.tell(now: 1000 + it) }
    end

    assert_equal 2, said.size
    [ "VACUUM nodes", "REINDEX INDEX CONCURRENTLY idx_nodes_embedding", "small collection" ].each { assert_includes said.first, it }
  end

  def test_only_a_blind_index_is_told_of
    memories(8) do |ids|
      told = 0
      VectorIndex.stub(:tell, -> { told += 1 }) do
        assert VectorIndex.trusted(ids) { it }
        refute with_blind_index { VectorIndex.trusted(ids) { it } }
      end
      assert_equal 1, told
    end
  end

  def test_what_is_wrong_with_it_for_a_collection
    memories(8) do
      assert_nil VectorIndex.fault(@namespace)
      assert_equal :torn, with_blind_index { VectorIndex.fault(@namespace) }
      one = ->(_ids, sql: VectorIndex::SQL, **) { sql == VectorIndex::ALL }
      assert_equal :crowded, VectorIndex.stub(:sees?, one) { VectorIndex.fault(@namespace) }
      assert_nil VectorIndex.stub(:sees?, ->(*, **) { raise Sequel::DatabaseError, "canceling statement" }) { VectorIndex.fault(@namespace) }
    end
  end

  # Alone, or with one other, a memory has nothing more to be found
  def test_few_memories_are_no_sign_of_it
    memories(1) { |ids| assert VectorIndex.sees?(ids) }
    memories(2) { |ids| assert VectorIndex.sees?(ids) }
    assert VectorIndex.sees?([])
  end

  def test_what_has_no_vector_or_was_forgotten_is_not_missed
    memories(3) do |ids|
      HTM.db[:nodes].where(id: ids.first).update(deleted_at: Time.now)
      assert VectorIndex.sees?([ *ids.drop(1), insert_node("without") ])
    end
  end

  def test_without_the_index_it_is_not_asked_and_the_setting_is_as_before
    in_memory do
      %w[on off].each do |before|
        HTM.db.run("SET LOCAL enable_indexscan = #{before}")

        assert_equal "off", VectorIndex.without { setting("enable_indexscan") }
        assert_equal before, setting("enable_indexscan")
      end
    end
  end

  def test_the_question_itself_leaves_the_settings_as_they_were
    memories(2) do |ids|
      names  = %w[enable_sort enable_indexscan]
      before = names.map { setting(it) }
      VectorIndex.sees?(ids)
      assert_equal before, names.map { setting(it) }
    end
  end

  # HTM's own teams
  def test_the_teams_that_compare_find_the_others_all_the_same
    memories(8) do |ids|
      team = Htmseek::Caretakers::InBatches.on("consolidator", HTM::Robots.team_class("consolidator").new(settings: Htmseek::Caretakers.settings))
      rows = HTM.with_namespace(@namespace) { with_blind_index { team.pending(50) } }

      assert_equal ids.sort, rows.map { it[:node_id] }.sort
      assert_empty rows.select { it[:other_id].nil? }
    end
  end
end
