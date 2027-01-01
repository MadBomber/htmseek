require "test_helper"

# "None" among the values that HTM is asked for
class LackingTest < ActiveSupport::TestCase
  Lacking = Htmseek::Memory::Lacking

  test "no value is one of those that will do" do
    asked = HTM::SqlBuilder.metadata_condition({ "room" => [ "hall", Lacking.of("room") ], "year" => 1998 })

    assert_equal %q[((metadata @> '{"room":"hall"}'::jsonb OR metadata @> '{"room":["hall"]}'::jsonb OR metadata @> '{"lacks":["room"]}'::jsonb) ] +
                 %q[AND (metadata @> '{"year":1998}'::jsonb OR metadata @> '{"year":[1998]}'::jsonb))], asked
  end

  test "every other value is asked for as before" do
    { "room" => { "lacks" => [ "year" ] }, :mood => { "lacks" => [ "mood", "x" ] } }.each do |key, value|
      assert_equal [ { key => value } ], HTM::SqlBuilder.metadata_documents(key, value)
    end
  end

  test "an HTM that no longer has what is gone before is refused at once, by name" do
    assert_match(/metadata_documents/, assert_raises(RuntimeError) { Lacking.before(Class.new) }.message)
  end
end
