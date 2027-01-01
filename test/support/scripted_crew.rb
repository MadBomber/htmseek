require_relative "../htmseek/crew_fakes"

# The crew with robots that follow a script (CrewFakes), on the real library:
# what they look up is really looked up. Three of them work at the same time;
# here one waits for the other, so that a run is told the same way each time.
class ScriptedCrew
  # Finds each claim in its first source, copies from it and says yes
  APPROVES = lambda do |message|
    next { text: "1 | known" } unless message.include?("Source ") # what the statements tell: see Skeptic::TOLD

    id, text = message.match(/^Source (.+?): (.{8,40}?)(?=[ .])/).captures
    { text: "all of it | #{id} | \"#{text}\" | yes\nverdict | supported\nanswers | yes" }
  end

  # @param plan [Hash] searches:, names:, chart:, question:
  # Copies the first source that it is given to read
  COPIES = lambda do |message|
    id, text = message.match(/^\[(\d+)\] \([^)]*\) (.+?[.!?])(?=\s|$)/).captures
    { text: "#{text.sub(/[.!?]\z/, "")} [#{id}]." }
  end

  # @param text [String, nil] the answer; nil: a copy of the first source
  # @param shelve [Array<Integer>, nil] the memories for the writer; nil: the first three it is shown
  # @param catalogue [Hash] and chart [Hash]: what these robots call their tools with
  def self.model(plan:, text: nil, shelve: nil, catalogue: {}, chart: nil, skeptic: APPROVES)
    CrewFakes::Model.new(
      planner: ->(_) { { tools: { plan: [ { names: [], chart: false, **plan } ] } } },
      librarian: ->(message) { { tools: { shelve: [ { ids: shelve || message.scan(/^\[(\d+)\]/).flatten.first(3).map(&:to_i), search_again: "" } ] } } },
      cataloguer: ->(_) { after(:librarian) && { tools: catalogue } },
      analyst: ->(_) { after(:cataloguer) && { tools: { draw_chart: [ chart ].compact } } },
      writer: text ? ->(_) { { text: } } : COPIES,
      skeptic:
    )
  end

  # Waits until a member of the crew at work has done its part
  def self.after(member)
    run = Htmseek::Crew.current
    500.times { run.page[:crew].any? { it[:robot] == member } ? break : sleep(0.005) }
    true
  end
end
