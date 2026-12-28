require "test_helper"

class ErrorReportTest < ActiveSupport::TestCase
  test "says an error in several lengths" do
    report = ErrorReport.new(PubmedImport::Unfinished.new(" one \ntwo"))

    assert_equal "PubmedImport::Unfinished:  one \ntwo", report.summary
    assert_equal "Unfinished:  one \ntwo", report.short
    assert_equal "one", report.first_line
    assert_nil ErrorReport.new(StandardError.new("")).first_line
  end

  test "an error that was never raised has no backtrace" do
    error = StandardError.new("no")

    assert_equal "StandardError: no\n", ErrorReport.new(error).with_backtrace(2)
    error.set_backtrace(%w[a b c])
    assert_equal "StandardError: no\na\nb", ErrorReport.new(error).with_backtrace(2)
  end

  test "an article waits again only for a passing problem, and not for ever" do
    article = Article.create!(pmid: "990001", title: "Knee", content: "Knee", state: "importing", attempts: 1)
    passing = ImportProblem.new(PubmedImport::Unfinished.new("later"))

    article.not_imported(passing, tries: 2)
    assert_equal %w[waiting later], article.values_at(:state, :error)
    article.not_imported(passing, tries: 1)
    assert_equal [ "failed", "Unfinished: later" ], article.values_at(:state, :error)
    article.not_imported(ImportProblem.new(ArgumentError.new("bad")), tries: 9)
    assert_equal [ "failed", "ArgumentError: bad" ], article.values_at(:state, :error)
  end
end
