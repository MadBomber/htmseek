# What was in an answer when it was recorded, and is another one's now (step
# 2.4): the charts of the journals and of the teams. It is asked for there, and put
# back in its place, so that the recording still tells whether it has changed.
module MovedAnswers
  private
    # @param query [String] of the charts, with its ?
    # @return [Hash] "journals" and "teams" as they were
    def moved_charts(query)
      get "/api/observatory/facets/journal#{query.presence&.then { "#{it}&" } || "?"}limit=12"
      assert_response :success
      journals = journals_of(response.parsed_body)
      get "/api/x/authors/teams#{query}"
      assert_response :success
      { "journals" => journals, "teams" => response.parsed_body }
    end

    # The rows as they are served. Only the name is the plugin's: see journals.js
    def journals_of(table)
      rows = table["rows"].map { |row| (row["value"] || "No journal given").then { |full| { "name" => full.split(" : ").first, "full" => full, "articles" => row["articles"] } } }
      { **table, "rows" => rows }
    end

    # @param charts [Hash] as the core answers now
    def with_moved_charts(charts, moved) = charts.flat_map { |name, chart| name == "change" ? [ [ name, chart ], *moved ] : [ [ name, chart ] ] }.to_h

end
