# frozen_string_literal: true

module Htmseek
  module Caretakers
    # What the teams and their decisions are called in plain English
    module Words
      # Each team: what it looks after, what it looks for, and what happens then
      TEAMS = {
        "tag_curator" => { name: "Tag curator", kind: "tag", looks: "Finds two tags for one idea: a plural, another spelling, the same term in two places.",
                           acts: "Moves the memories to one of them and retires the other.", none: "No two tags are spelled alike." },
        "consolidator" => { name: "Consolidator", kind: "proposition", looks: "Finds memories that say the same thing in other words.",
                            acts: "Keeps the better one, or writes one that has all the facts.", none: "No two memories are close enough to be the same." },
        "contradiction_detector" => { name: "Contradiction detector", kind: "proposition", looks: "Finds memories about one subject that cannot both be true.",
                                      acts: "Retires the outdated one, or notes the conflict and keeps both.", none: "No memories about one subject are left to compare." },
        "entity_curator" => { name: "Entity curator", kind: "entity", looks: "Finds two records of one real thing: an abbreviation, a synonym.",
                              acts: "Lets one stand for both. Or notes that they are different things.", none: "No two entities have names alike." },
        "archivist" => { name: "Archivist", kind: "article", looks: "Finds old memories nobody has asked for in 90 days.",
                         acts: "Replaces a group of them with one digest.", none: "There is nothing to archive. An article that has propositions is never archived here, because they would lose it." },
        "profile_keeper" => { name: "Profile keeper", kind: "entity", looks: "Reads new memories about people and things that have a profile.",
                              acts: "Adds, corrects or removes one line of the profile.", none: "No entity has a profile, so there is nothing to keep." }
      }.freeze

      module_function

      def commas(number) = number.to_s.gsub(/(?<=\d)(?=(\d{3})+\z)/, ",")
      def plural(number, one, many = "#{one}s") = "#{commas(number)} #{number == 1 ? one : many}"
      def shorten(text, max = 90) = text.length > max ? "#{text[0, max - 1].rstrip}…" : text

      # @param share [Float] 0 to 1
      # @return [String]
      def percent(share) = "#{(share.to_f * 100).clamp(0, 100).floor}%"

      # What a decision would do, for the proposal and for the question before it is applied
      #
      # @param decision [Rehearsal::Decision]
      # @param sides [Array<Hash>] see Sides
      # @return [Hash] see Account
      def describe(decision, sides) = Account.new(decision, sides).to_h
    end
  end
end
