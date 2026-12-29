# frozen_string_literal: true

require_relative "pins/pins_helper"

# The teams that compare memories look at them a batch at a time
class CaretakersInBatchesTest < Minitest::Test
  include PinDatabase

  InBatches = Htmseek::Caretakers::InBatches
  Looked    = InBatches::Looked

  # As HTM's teams: what it looks at is what #unreviewed_sql lets through
  class Team
    attr_reader :asked

    def initialize = @asked = []
    def slug = "consolidator"

    def pending(limit)
      HTM.db[Sequel[:nodes].as(:n)].where(unreviewed_sql).order(:id).limit(limit).select_map(:id).tap { @asked << it }.map { { node_id: it } }
    end

    private

    def unreviewed_sql(table = "n") = Sequel.lit("#{table}.metadata->'robot_review'->>? IS NULL", slug)
  end

  def team = @team ||= InBatches.on("consolidator", Team.new)

  # Memories of a namespace of their own, the newest first
  def memories(count)
    in_memory do
      ids = Array.new(count) { insert_node("m#{it}", updated_at: Time.now - 100 + it, embedding: "{1:0.5,#{it + 2}:0.5}/2000") }
      HTM.with_namespace(@namespace) { yield ids.reverse }
    end
  end

  def with(name, value)
    old = InBatches.const_get(name)
    InBatches.send(:remove_const, name)
    InBatches.const_set(name, value)
    yield
  ensure
    InBatches.send(:remove_const, name)
    InBatches.const_set(name, old)
  end

  def test_only_the_teams_that_compare_look_in_batches
    assert_kind_of InBatches, team
    refute_kind_of InBatches, InBatches.on("tag_curator", Team.new)
  end

  # Without the index each memory is compared with all, which takes long
  def test_when_the_index_is_blind_fewer_are_compared_at_once
    memories(5) do |ids|
      blind { with(:FEW, 2) { assert_equal ids.sort, team.pending(50).map { it[:node_id] }.sort } }

      assert_equal ids.each_slice(2).map(&:sort), team.asked
      assert_empty team.looked.told
    end
  end

  # The time is up within a batch: what was compared until then counts, and the next look goes on behind it
  def test_a_blind_look_also_ends_in_time_and_leaves_its_notes
    memories(5) do |ids|
      clock = [ 0, 0, 0, 0, InBatches::SECONDS + 1 ]
      team.define_singleton_method(:now) { clock.size > 1 ? clock.shift : clock.first }
      blind { with(:FEW, 2) { assert_equal ids.first(4).sort, team.pending(50).map { it[:node_id] }.sort } }
      team.remember(Set[])

      assert_equal Looked.new(seen: 4, of: 5), team.looked
      clock.replace([ 0 ])
      assert_equal ids.last(1), team.pending(50).map { it[:node_id] }
    end
  end

  def blind(&) = Htmseek::Memory::VectorIndex.stub(:sees?, false, &)

  def test_every_memory_is_looked_at_once_the_newest_first
    memories(5) do |ids|
      with(:BATCH, 2) { assert_equal ids.sort, team.pending(50).map { it[:node_id] }.sort }

      assert_equal ids.each_slice(2).map(&:sort), team.asked
      assert_equal Looked.new(seen: 5, of: 5), team.looked
      assert_empty team.looked.told
    end
  end

  def test_it_ends_after_so_many_and_says_how_far_it_came
    memories(5) do |ids|
      with(:BATCH, 2) { with(:MOST, 3) { assert_equal ids.first(3).sort, team.pending(50).map { it[:node_id] }.sort } }

      assert_equal({ looked_at: 3, of: 5 }, team.looked.told)
    end
  end

  # @param open [Array<Integer>] of what is found
  # @return [Array<Integer>] what one look compared, in the order it did
  def look(open = [])
    team.asked.clear
    team.pending(50)
    team.remember(open.to_set)
    team.asked.flatten
  end

  def test_the_next_look_goes_on_where_this_one_stopped_and_starts_over_at_the_end
    memories(5) do |ids|
      with(:BATCH, 1) do
        with(:MOST, 2) { assert_equal [ ids[0, 2], ids[2, 2], ids[4, 1], ids[0, 2] ], Array.new(4) { look } }
      end
    end
  end

  # A case is there again at the next look, but does not keep the others from being compared
  def test_what_waits_for_somebody_comes_after_what_nobody_has_compared
    memories(5) do |ids|
      with(:BATCH, 1) do
        with(:MOST, 3) do
          assert_equal ids.first(3), look(ids.first(2))
          assert_equal [ *ids.last(2), ids.first ], look(ids.first(1))
          assert_equal ids.first(3), look, "it starts over"
        end
      end
    end
  end

  def test_a_memory_that_changed_is_compared_again
    memories(4) do |ids|
      with(:MOST, 2) do
        look
        HTM.db[:nodes].where(id: ids.first).update(updated_at: Time.now + 60)

        assert_equal ids.values_at(0, 2).sort, look.sort
      end
    end
  end

  # HTM's query would else compare with all memories one by one, see #near. When the index
  # does not see what is there, that is what it has to do
  def test_a_batch_is_looked_up_in_the_index_and_only_that_unless_it_is_blind
    memories(1) do
      settings = -> { %w[enable_sort enable_indexscan].map { |name| HTM.db.fetch("SHOW #{name}").single_value } }
      before   = settings.call
      during   = nil
      team.define_singleton_method(:unreviewed_sql) { |table = "n"| (during = settings.call if @batch) && nil || super(table) }

      { true => [ "off", before.last ], false => %w[on off] }.each do |sees, expected|
        Htmseek::Memory::VectorIndex.stub(:sees?, sees) { team.pending(9) }
        assert_equal [ expected, before ], [ during, settings.call ]
      end
    end
  end

  # What a look compared is its own business
  def test_a_look_writes_nothing_to_the_memories
    memories(3) do
      rows   = -> { HTM.db[:nodes].where(namespace: @namespace).select_order_map(%i[id updated_at metadata]) }
      before = rows.call
      with(:MOST, 1) { 2.times { look } }

      assert_equal before, rows.call
    end
  end

  def test_it_ends_after_so_long
    memories(5) do
      with(:BATCH, 2) { with(:SECONDS, -1) { assert_empty team.pending(50) } }

      assert_equal({ looked_at: 0, of: 5 }, team.looked.told)
    end
  end

  # The team is asked the same way when somebody closes a case
  def test_afterwards_the_team_asks_as_before
    memories(1) { team.pending(9) }

    refute_match(/ IN /, HTM.db.literal(team.send(:unreviewed_sql)))
  end

  def test_the_page_is_told_only_of_what_was_not_looked_at
    found = Htmseek::Caretakers::Queue::Found.none("ready")

    refute_includes found.to_h.keys, :of
    assert_equal [ 3, 5 ], found.with(looked: Looked.new(seen: 3, of: 5)).to_h.values_at(:looked_at, :of)
  end

  # HTM's own: with nothing to compare they ask the database and find nothing
  def test_htm_s_teams_take_it
    InBatches::TEAMS.each do |slug|
      own = InBatches.on(slug, HTM::Robots.team_class(slug).new(settings: Htmseek::Caretakers.settings))

      memories(2) { |ids| assert_equal ids.sort, own.pending(9).map { it[:node_id] }.uniq.sort, slug }
    end
  end
end
