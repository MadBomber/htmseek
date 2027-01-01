require "test_helper"
require_relative "../../support/accepts_a_query"

# Every mark of the Distributions tab, chosen: the number beside it is what one gets.
# Where a second value widens, it is what one gets of that value alone among the others.
class ChartsMarksTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery

  QUERIES.each do |query|
    test "every mark of #{query.inspect} gives what it says" do
      shelve_long
      @string = numbered(query)
      Htmseek::Memory.forget_recalls
      charts = ask("charts")

      bars(charts)
      squares(charts)
      years(charts)
    end
  end

  private
    def ask(name) = answering { get("/c/#{@shelf.slug}/api/#{name}?#{@string}") } && response.parsed_body

    def asked = Htmseek::Query.read(@string)

    def total_of(query) = result(query.to_s).total

    def filter(text) = Htmseek::Query::Filter.read(text)

    def bars(charts)
      marks = charts["groups"].flat_map { |group| group["values"].reject { it["on"] }.map { [ group, it ] } }
      assert_not_empty marks, "#{@string}: no bar"
      marks.each do |group, value|
        chosen = filter(value["filter"])
        alone = group["widens"] ? others(group["of"]).reduce(asked) { |query, other| query.without(other) } : asked
        assert_equal total_of(alone.with(chosen)), value["count"], "#{@string}: #{value["filter"]}"
        assert_operator total_of(asked.with(chosen)), :>=, charts["total"], value["filter"] if group["widens"]
      end
    end

    # @return [Array<Htmseek::Query::Filter>] those of a facet that are chosen, and "none" as one of them
    def others(of) = of.delete_prefix("facet.").then { |key| [ *asked.filters_of(:facet, key), filter("facet.lacks.#{key}") ] }

    def squares(charts)
      grid = charts["grid"]
      assert grid, "#{@string}: no grid"
      assert_not_empty grid["rows"], "#{@string}: no square"
      grid["rows"].each do |row|
        grid["spans"].zip(row["cells"]).each do |(first, last), count|
          assert_equal total_of(asked.with(filter(row["filter"])).in_years(first..last)), count, "#{@string}: #{row["filter"]} #{first}"
        end
      end
    end

    def years(charts)
      chosen = asked.years
      marks = charts["years"]["now"].select { |year, _| chosen.nil? || chosen.cover?(year) }
      assert_not_empty marks, "#{@string}: no year"
      marks.each do |year, count|
        assert_equal total_of(asked.in_years(year..year)), count, "#{@string}: #{year}"
      end
    end
end
