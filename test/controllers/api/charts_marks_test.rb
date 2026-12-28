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
      teams(ask("x/authors/teams"))
    end
  end

  private
    def ask(name) = answering { get("/c/#{@shelf.slug}/api/#{name}?#{@string}") } && response.parsed_body

    def asked = Htmseek::Query.read(@string)

    def total_of(query) = result(query.to_s).total

    def filter(text) = Htmseek::Query::Filter.read(text)

    def bars(charts)
      charts["groups"].each do |group|
        group["values"].reject { it["on"] }.each do |value|
          chosen = filter(value["filter"])
          alone = group["widens"] ? asked.filters_of(chosen.kind, chosen.key).reduce(asked) { |query, other| query.without(other) } : asked
          assert_equal total_of(alone.with(chosen)), value["count"], "#{@string}: #{value["filter"]}"
          assert_operator total_of(asked.with(chosen)), :>=, charts["total"], value["filter"] if group["widens"]
        end
      end
    end

    def squares(charts)
      charts["grid"]&.then do |grid|
        grid["rows"].each do |row|
          grid["spans"].zip(row["cells"]).each do |(first, last), count|
            assert_equal total_of(asked.with(filter(row["filter"])).in_years(first..last)), count, "#{@string}: #{row["filter"]} #{first}"
          end
        end
      end
    end

    def years(charts)
      chosen = asked.years
      charts["years"]["now"].select { |year, _| chosen.nil? || chosen.cover?(year) }.each do |year, count|
        assert_equal total_of(asked.in_years(year..year)), count, "#{@string}: #{year}"
      end
    end

    # As teams.js narrows: to all the documents of a team, when one filter can name them
    def teams(answer)
      answer["rows"].each do |team|
        ids = team["articles"].map { it["id"] }
        assert_equal ids.size, total_of(asked.with(filter("only..#{ids.join("-")}"))), "#{@string}: #{team["name"]}"
      end
    end
end
