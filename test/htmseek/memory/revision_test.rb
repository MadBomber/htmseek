require "test_helper"

# An instance answers from what it recalled before, until it is told that the
# collection is another now
class MemoryRevisionTest < ActiveSupport::TestCase
  # Counts how often an instance had to forget
  class Instance
    attr_reader :forgot

    def initialize = @forgot = 0
    def long_term_memory = self
    def clear_cache! = @forgot += 1
  end

  setup { Htmseek::Memory.reset! }
  teardown { Htmseek::Memory.reset! }

  # @return [Array<Integer>] how often it had forgotten, at each use
  def forgotten(*uses)
    instance = Instance.new
    HTM.stub(:new, instance) do
      uses.map { |given| Htmseek::Memory.with("Atlas Test", namespace: "here", **given, &:forgot) }
    end
  end

  test "another revision is forgotten for once, the same one is not" do
    assert_equal [ 0, 0, 1, 1, 2 ], forgotten({ revision: 3 }, { revision: 3 }, { revision: 4 }, { revision: 4 }, { revision: 3 })
  end

  test "who says no revision changes nothing" do
    assert_equal [ 0, 0, 0 ], forgotten({ revision: 3 }, {}, { revision: 3 })
  end

  test "what was recalled before anybody said a revision is not trusted" do
    assert_equal [ 0, 1 ], forgotten({}, { revision: 3 })
  end

  test "forget_recalls and a new revision together are one" do
    instance = Instance.new
    HTM.stub(:new, instance) do
      Htmseek::Memory.with("Atlas Test", namespace: "here", revision: 1) { it }
      Htmseek::Memory.forget_recalls
      assert_equal 1, Htmseek::Memory.with("Atlas Test", namespace: "here", revision: 2, &:forgot)
      assert_equal 1, Htmseek::Memory.with("Atlas Test", namespace: "here", revision: 2, &:forgot)
    end
  end
end
