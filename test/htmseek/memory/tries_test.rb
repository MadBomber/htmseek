require "test_helper"

class TriesTest < ActiveSupport::TestCase
  test "each step of each memory is tried again some times, and anew when it is forgotten" do
    ids   = [ remember_document(1).node_id, remember_document(2).node_id ]
    pairs = ids.product(%i[tags])
    tries = Htmseek::Memory::Tries

    assert_equal [ pairs, pairs, pairs, [] ], Array.new(4) { tries.another(pairs) }
    assert_equal [ [ ids.first, :entities ] ], tries.another([ [ ids.first, :entities ] ])
    tries.forget([ ids.last ], :tags)
    assert_equal [ pairs.last ], tries.another(pairs)
  end

  test "jobs that were lost are counted apart from models that did not answer" do
    pair  = [ [ remember_document(1).node_id, :tags ] ]
    tries = Htmseek::Memory::Tries

    assert_equal [ pair, pair, pair, [] ], Array.new(4) { tries.another(pair, :lost) }
    assert_equal pair, tries.another(pair)
    assert_empty tries.another([])
  end
end
