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

    def pending(limit)
      HTM.db[Sequel[:nodes].as(:n)].where(unreviewed_sql).order(:id).limit(limit).select_map(:id).tap { @asked << it }.map { { node_id: it } }
    end

    private

    def unreviewed_sql(table = "n") = Sequel.lit("#{table}.metadata->'robot_review'->>? IS NULL", "team")
  end

  def team = @team ||= InBatches.on("consolidator", Team.new)

  # Memories of a namespace of their own, the newest first
  def memories(count)
    in_memory do
      ids = Array.new(count) { insert_node("m#{it}", updated_at: Time.now + it, embedding: "{1:0.5,#{it + 2}:0.5}/2000") }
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
