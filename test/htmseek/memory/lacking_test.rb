require "test_helper"

# "None" among the values that HTM is asked for
class LackingTest < ActiveSupport::TestCase
  Lacking = Htmseek::Memory::Lacking

  test "no value is one of those that will do" do
    asked = HTM::SqlBuilder.metadata_condition({ "room" => [ "hall", Lacking.of("room") ], "year" => 1998 })

    assert_equal %q[((metadata @> '{"room":"hall"}'::jsonb OR metadata @> '{"room":["hall"]}'::jsonb OR ((metadata @> '{"lacks":["room"]}'::jsonb))) ] +
                 %q[AND (metadata @> '{"year":1998}'::jsonb OR metadata @> '{"year":[1998]}'::jsonb))], asked
  end
end
