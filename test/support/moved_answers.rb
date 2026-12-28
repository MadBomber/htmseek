# What was in an answer when it was recorded, and is another one's now (step
# 2.4): how many articles are by somebody of the name that was searched for. It
# is asked for there, and put back in its place, so that the recording still
# tells whether it has changed.
module MovedAnswers
  private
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
