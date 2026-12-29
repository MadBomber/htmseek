require "test_helper"
require "tmpdir"

class ProgressFileTest < ActiveSupport::TestCase
  setup    { @folder = File.join(Dir.mktmpdir, "progress") }
  teardown { FileUtils.remove_entry(File.dirname(@folder)) }

  def files = Dir.children(@folder).sort.to_h { [ it, File.read(File.join(@folder, it)) ] }

  # A class of tests that Minitest does not run
  def tests(*names) = Class.new(Minitest::Test) { names.each { |name| define_method(name) { } } }

  test "the file says how many are done and how many there are, from the start to the end" do
    file = ProgressFile.new(@folder, total: 3, process: 71)
    said = [ -> { file.start }, *[ -> { file.record(:any) } ] * 3 ].map { it.call && files }

    assert_equal [ "0 3", "1 3", "2 3", "3 3" ], said.map { it.fetch("71.txt") }
    assert_equal [ %w[71.txt] ] * 4, said.map(&:keys), "nothing is left beside it"
    assert_predicate file, :passed?
  end

  # A worker that reports a result would die of it, and the run would wait for the others for ever
  test "a folder that cannot be written to does not stop the tests" do
    FileUtils.mkdir_p(@folder)
    file = ProgressFile.new(File.join(FileUtils.touch(File.join(@folder, "a file")).first, "below"), total: 1)
    assert_nothing_raised { [ file.start, file.record(:any) ] }
    assert_equal "1 1", file.line
  end

  test "each process has a file of its own, and the sum over them is the run" do
    [ [ 4, 10 ], [ 5, 2 ] ].each { |process, total| ProgressFile.new(@folder, total:, process:).tap(&:start).record(:any) }

    assert_equal({ "4.txt" => "1 10", "5.txt" => "1 2" }, files)
    assert_equal [ 2, 12 ], files.values.map { it.split.map(&:to_i) }.transpose.map(&:sum)
  end

  test "the total is that of the tests the run will run, not of all there are" do
    classes = [ tests(:test_a, :test_b, :helper), tests(:test_c) ]

    assert_equal 3, ProgressFile.total(classes, {})
    assert_equal 2, ProgressFile.total(classes, { include: "/test_[ac]/" })
    assert_equal 1, ProgressFile.total(classes, { exclude: "/test_[ac]/" })
  end

  test "without the setting there is no reporter and no file, with it there is one" do
    before = Minitest.reporter
    Minitest.reporter = []
    ProgressFile.minitest_plugin_init({}, env: {})
    ProgressFile.minitest_plugin_init({}, env: { ProgressFile::SETTING => "" })
    assert_empty Minitest.reporter
    assert_not File.exist?(@folder)

    ProgressFile.minitest_plugin_init({}, env: { ProgressFile::SETTING => @folder })
    assert_equal [ ProgressFile ], Minitest.reporter.map(&:class)
    assert_match(/\A0 \d+\z/, Minitest.reporter.first.line)
  ensure
    Minitest.reporter = before
  end

  test "this run has one when it is asked for" do
    assert_includes Minitest.extensions, ProgressFile
  end
end
