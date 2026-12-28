require "test_helper"
require "support/narrowing"
require "support/scripted_models"

# A model that does not answer is asked once for a request, whatever is counted
class TroubleTest < ActiveSupport::TestCase
  include Narrowing
  include ScriptedModels

  setup { fill_shelves }

  def without_the_model(&) = with_models(broken: { embedding_generator: RuntimeError.new("down") }, &)

  test "narrowed sets do not ask again, and share what went wrong" do
    without_the_model do
      set = result("q=shade&m=1")
      set.total
      set.narrowed { it.in_years(1998..2001) }.total

      assert_equal [ :embedding_generator ], asked
      assert set.narrowed { it.in_years(2001..2005) }.trouble
    end
  end

  test "what goes wrong for a narrowed set is wrong for the request" do
    without_the_model do
      set = result("q=shade&m=1")
      set.narrowed { it.in_years(1998..2001) }.total

      assert set.trouble
      set.total
      assert_equal [ :embedding_generator ], asked
    end
  end
end
