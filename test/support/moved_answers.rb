# What was in an answer when it was recorded, and is another one's now (step
# 2.4): the charts of the journals and of the teams, and how many articles are
# by somebody of the name that was searched for. It is asked for there, and put
# back in its place, so that the recording still tells whether it has changed.
module MovedAnswers
  private
    # @param query [String] of the charts, with its ?
    # @return [Hash] "journals" and "teams" as they were
    def moved_charts(query)
      get "/api/observatory/facets/journal#{query.presence&.then { "#{it}&" } || "?"}limit=1000"
      journals = response.status == 200 ? journals_of(response.parsed_body) : { "rows" => [], "count" => 0, "once" => 0 }
      get "/api/x/authors/teams#{query}"
      { "journals" => journals, "teams" => response.parsed_body }
    end

    # The names, their order and how many there are is the PubMed plugin's now: journals.js
    def journals_of(table)
      rows = table["rows"].map { |row| (row["value"] || "No journal given").then { |full| { "name" => full.split(" : ").first, "full" => full, "articles" => row["articles"] } } }
      { "rows" => rows.sort_by { [ -it["articles"].size, it["name"].downcase ] }.first(12), "count" => table["count"], "once" => table["once"] }
    end

    # @param charts [Hash] as the core answers now
    def with_moved_charts(charts, moved) = charts.flat_map { |name, chart| name == "change" ? [ [ name, chart ], *moved ] : [ [ name, chart ] ] }.to_h

    # @param events [Array<Hash>, Hash] of a search, or what was wrong with it
    def with_names(events)
      return events unless events.is_a?(Array)

      events.map do |event|
        next event unless event["event"] == "plan"

        plan = event["data"]
        get "/api/x/authors/count?#{{ q: plan["query"] }.to_query}"
        event.merge("data" => { **plan.except("call"), "by_name" => response.parsed_body["articles"], "call" => plan["call"] })
      end
    end
end
