require "test_helper"
require "support/narrowing"

# The rows of some documents, and of nothing else
class DatasetOfSomeTest < ActiveSupport::TestCase
  include Narrowing

  setup { fill_shelves }

  def rows(*keys) = @shelf.within { Htmseek::Graph.rows(HTM.db, documents: ids(*keys)) }
  def all = @shelf.within { Htmseek::Graph.rows(HTM.db) }

  # A proposition taken from the first memory of a book
  def take_from(key, content)
    HTM.db[:nodes].insert(content:, namespace: @shelf.namespace, occurred_at: Time.now, metadata: Sequel.pg_jsonb({})).tap do |id|
      HTM::Models::NodeLink.dataset.insert(from_node_id: id, to_node_id: named(key).node_id, kind: "derived_from")
    end
  end

  def alike(one, two) = HTM.db[:node_relationships].insert(source_id: one, target_id: two, origin: "embedding_similarity", weight: 0.9)

  test "all documents give the same rows as no limit" do
    take_from(:ferns, "Slugs eat ferns.")
    everything, some = all, rows(*BOOKS.keys)

    everything.each { |kind, list| assert_equal list, some.fetch(kind), kind.to_s }
  end

  test "of some there is only what hangs on them" do
    of_ferns, of_mint = take_from(:ferns, "Slugs eat ferns."), take_from(:mint, "Mint spreads.")
    mention(of_ferns, "slug" => "pest")
    alike(of_ferns, of_mint)
    alike(named(:ferns).node_id, named(:hostas).node_id)
    found = rows(:ferns, :hostas)

    assert_equal ids(:ferns, :hostas).sort, found[:documents].map { it[:id] }
    assert_equal [ of_ferns ], found[:memories].map { it[:id] }
    assert_equal [ named(:ferns).node_id, named(:hostas).node_id ], found[:pieces].map { it[:node_id] }
    assert_equal %w[fern hosta slug], found[:entities].map { it[:name] }.sort
    assert_equal %w[beds:north], found[:tags].map { it[:name] }
    assert_equal [ [ named(:ferns).node_id, named(:hostas).node_id ] ], found[:relationships].map { it.values_at(:source_id, :target_id) }
    assert_equal 3, found[:listings].size
  end

  test "a name that was merged into another brings that one" do
    @shelf.within do
      slug, aphid = %w[slug aphid].map { HTM::Models::Entity.first(name: it) }
      HTM.db[:entities].where(id: slug.id).update(merged_into_id: aphid.id)
    end

    assert_equal %w[aphid fern slug], rows(:ferns)[:entities].map { it[:name] }.sort
  end

  test "nothing of nothing" do
    assert rows.values.all?(&:empty?)
  end

  test "the last few are kept, and another revision is another one" do
    parts = Htmseek::Dataset::Parts.new
    made  = []
    ask   = ->(key) { parts.fetch(key) { made << key && key } }
    [ 1, 2, 1, *3..9, 1, 2 ].each { ask.call(it) }

    assert_equal [ 1, 2, *3..9, 2 ], made
    one = Htmseek::Dataset.part(@shelf, ids(:ferns))
    assert_same one, Htmseek::Dataset.part(@shelf, ids(:ferns))
    assert_not_same one, Htmseek::Dataset.part(@shelf, ids(:ferns), revision: @shelf.revision + 1)
  end
end
