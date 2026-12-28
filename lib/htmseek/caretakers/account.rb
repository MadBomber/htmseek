# frozen_string_literal: true

require_relative "account_of_memories"
require_relative "account_of_entities"

module Htmseek
  module Caretakers
    # What a decision would do, in plain English. There is one method for each
    # action a robot can take, named after it. Each gives
    #
    #   verdict: change, keep or note; title:, changes: [String],
    #   undo: how it can be undone, back: whether the page can do that,
    #   marks: { side id => keep, go or note }, and as it applies
    #   reason: the robot's, text: a new or rewritten memory
    class Account
      include AccountOfMemories
      include AccountOfEntities

      # @param decision [Rehearsal::Decision]
      # @param sides [Array<Hash>] see Sides
      def initialize(decision, sides)
        @decision = decision
        @sides    = sides
        @names    = sides.to_h { [ it[:id], called(it) ] }
      end

      # @return [Hash]
      def to_h = public_send(@decision.action)

      def pass
        back = @sides.first&.dig(:kind) == "tag" ? "after the app was restarted, as HTM does not store this for tags" : "when one of its memories changes"
        { verdict: "keep", title: "Leave everything as it is", changes: [ "No memory changes. The case goes off the list." ],
          undo: "Nothing to undo. The case comes back #{back}.", back: false, marks: {} }
      end

      def merge_tags
        from, into = arguments.values_at(:from, :into)
        ids = @sides.to_h { it.values_at(:name, :id) }
        { verdict: "change", title: "Merge #{from} into #{into}", marks: { ids[from] => "go", ids[into] => "keep" }.except(nil),
          changes: [ "#{Words.plural(result[:links_moved], "memory gets", "memories get")} the tag #{into}.", retired_tags(from, result[:tags_retired]) ],
          undo: "This cannot be undone here. HTM keeps the retired tag as deleted, but nothing moves the memories back.", back: false }
      end

      private

      def arguments = @decision.arguments
      def result    = @decision.result

      def retired_tags(from, count)
        "#{count == 1 ? "The tag #{from} is" : "#{Words.plural(count, "tag")}, #{from} and those below it, are"} retired."
      end

      # @return [String, nil]
      def name_of(id) = @names[id]

      # @return [String] what a side is called, or the beginning of what it says
      def called(side) = Words.shorten(side[%w[article proposition].include?(side[:kind]) ? :text : :name])
    end
  end
end
