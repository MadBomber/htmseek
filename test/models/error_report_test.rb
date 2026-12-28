require "test_helper"

class ErrorReportTest < ActiveSupport::TestCase
  test "says an error in several lengths" do
    report = ErrorReport.new(HTM::EmbeddingError.new(" one \ntwo"))

    assert_equal "HTM::EmbeddingError:  one \ntwo", report.summary
    assert_equal "EmbeddingError:  one \ntwo", report.short
    assert_equal "one", report.first_line
    assert_nil ErrorReport.new(StandardError.new("")).first_line
  end

  test "an error that was never raised has no backtrace" do
    error = StandardError.new("no")

    assert_equal "StandardError: no\n", ErrorReport.new(error).with_backtrace(2)
    error.set_backtrace(%w[a b c])
    assert_equal "StandardError: no\na\nb", ErrorReport.new(error).with_backtrace(2)
  end

  test "a document waits again only for a passing problem, and not for ever" do
    document = make_document(1, now: :storing, attempts: 1)
    passing = ImportProblem.new(IOError.new("later"))

    document.not_imported(passing, tries: 2)
    assert_equal %w[waiting later], [ state_of(document), document.error ]
    document.not_imported(passing, tries: 1)
    assert_equal [ "failed", "IOError: later" ], [ state_of(document), document.error ]
    document.not_imported(ImportProblem.new(ArgumentError.new("bad")), tries: 9)
    assert_equal [ "failed", "ArgumentError: bad" ], [ state_of(document), document.error ]
  end
end
