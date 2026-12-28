require "test_helper"

# Whether the relations of a memory were looked for
class MemoryRelationsTest < ActiveSupport::TestCase
  Relations = Htmseek::Memory::Relations

  setup { @node = remember_document(1).node_id }

  def found? = !Relations.found.where(node_id: @node).empty?

  test "a job that began before the last one was asked for does not count for that one" do
    Relations.asked(@node)
    assert_not found?
    Relations.doing(@node) { Relations.asked(@node) }
    assert_not found?
    assert_equal 7, Relations.doing(@node) { 7 }
    assert found?
  end

  test "a job that ran while the memory was forgotten does not count" do
    Relations.asked(@node)
    node = HTM.db[:nodes].where(id: @node)
    Relations.doing(@node) { node.update(deleted_at: Time.now) }
    node.update(deleted_at: Time.now)
    Relations.doing(@node) { node.update(deleted_at: nil) }
    assert_not found?
    Relations.doing(@node) { nil }
    assert found?
  end

  test "a job does not count when its memory was forgotten and brought back while it ran" do
    Relations.asked(@node)
    Relations.doing(@node) { Relations.anew([ @node ]) }
    assert_not found?
    Relations.doing(@node) { nil }
    Relations.anew([ @node ])
    assert found?, "what is done stays done"
  end

  test "one that fails leaves them to be looked for" do
    Relations.asked(@node)
    assert_raises(IOError) { Relations.doing(@node) { raise IOError } }
    assert_not found?
  end

  test "memories that are gone and those already known change nothing" do
    Relations.asked(999_999_999)
    Relations.known(HTM.db[:nodes].where(id: @node).select(:id)) # of the namespace
    assert found?
  end
end
