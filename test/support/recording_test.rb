require "test_helper"
require "tmpdir"
require_relative "recording"
require_relative "stable_sorting"
require_relative "fake_models"

class RecordingTest < ActiveSupport::TestCase
  ANSWER = { "name" => "a", "list" => [ 1, 2 ], "rows" => [ { "score" => 0.5, "ms" => 3 } ], "page" => "p-1" }.freeze

  setup do
    @folder = Dir.mktmpdir
    @recording = Recording.new("some/answer", names: { "p-1" => "<page>" }, folder: @folder)
    @recording.write(ANSWER)
  end
  teardown { FileUtils.remove_entry(@folder) }

  test "the same answer has no differences, nor has one that took longer or is a hair off" do
    assert_empty @recording.differences(ANSWER)
    assert_empty @recording.differences(ANSWER.merge("rows" => [ { "score" => 0.5009, "ms" => 900 } ]))
  end

  test "every change is told, with its place" do
    { "/name was \"a\"" => { "name" => "b" }, "/list has 1 items, not 2" => { "list" => [ 1 ] }, "/list/1 was 2" => { "list" => [ 1, 3 ] }, "/new is new" => { "new" => nil },
      "/rows/0/score was 0.5" => { "rows" => [ { "score" => 0.51, "ms" => 3 } ] }, "/rows/0/ms was" => { "rows" => [ { "score" => 0.5, "ms" => nil } ] },
      "/page was" => { "page" => "p-2" }, "/list/0 was 1" => { "list" => [ "1", 2 ] } }.each do |told, change|
      assert_match told, @recording.differences(ANSWER.merge(change)).first
    end
    assert_match "/name is gone", @recording.differences(ANSWER.except("name")).first
    assert_match "another order", @recording.differences(ANSWER.to_a.reverse.to_h).first
  end

  test "it is written so that a diff can be read" do
    assert_equal %({"name":"a","list":[1,2],"rows":[{"score":0.5,"ms":"<varies>"}],"page":"<page>"}\n), File.read(File.join(@folder, "some/answer.json"))
    @recording.write("rows" => Array.new(2) { { "text" => "a" * 100 } })
    assert_equal 6, File.readlines(File.join(@folder, "some/answer.json")).grep(/[\[\]{}]/).size
  end
end

class StableSortingTest < ActiveSupport::TestCase
  ROWS = Array.new(50) { [ it % 3, it ] }.freeze

  test "equal things stay in their order" do
    StableSorting.during do
      assert_equal ROWS.group_by(&:first).sort.flat_map(&:last), ROWS.sort_by(&:first)
      assert_equal ROWS.select { it.first == 2 }.first(5), ROWS.max_by(5, &:first)
      assert_equal [ [ :b, 1 ], [ :a, 2 ], [ :c, 2 ] ], { a: 2, b: 1, c: 2 }.sort_by(&:last)
      assert_raises(ArgumentError) { [ 1, "a" ].sort_by(&:itself) }
    end
  end

  test "it is as always otherwise" do
    refute StableSorting.on
    assert_equal [ 1, 2, 3 ], [ 3, 1, 2 ].sort_by(&:itself)
    assert_equal [ 3 ], [ 3, 1, 2 ].max_by(1, &:itself)
  end
end

class FakeModelsTest < ActiveSupport::TestCase
  setup { @models = FakeModels.new(MemoryFixture.new) }

  test "a question gets the vector of what it is most like, always the same" do
    vector = @models.embedding("cytarabine for leukemia")
    assert_equal 768, vector.size
    assert_equal vector, @models.embedding("cytarabine for leukemia")
    refute_equal vector, @models.embedding("knee pain")
  end

  test "it knows the tags whose words are in the question" do
    assert(@models.tags("does exercise help").all? { it.end_with?("exercise") })
    assert_empty @models.tags("zzz")
  end

  test "they are gone afterwards" do
    before = [ HTM.config.embedding_generator, HTM.config.tag_extractor ]
    @models.during { refute_equal before.first, HTM.config.embedding_generator }
    assert_equal before, [ HTM.config.embedding_generator, HTM.config.tag_extractor ]
  end
end
