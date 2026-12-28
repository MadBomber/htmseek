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
