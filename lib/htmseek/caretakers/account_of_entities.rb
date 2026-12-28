# frozen_string_literal: true

module Htmseek
  module Caretakers
    # The part of Account about decisions on entities and their profiles
    module AccountOfEntities
      # Why HTM needs no robot, by the rule it went by
      RULES = Hash.new("The names are plainly the same, so HTM needs no robot for this.")
                  .merge(same_identifier: "Both have the same identifier in a published authority, so HTM needs no robot for this.").freeze

      def merge_entities
        gone, into, rule = result.values_at(:merged, :into, :rule)
        name     = name_of(gone)
        other    = name_of(into) || "the other entity"
        articles = @sides.find { it[:id] == gone }&.dig(:facts, 1)
        { verdict: "change", title: "Let #{other} stand for #{name}", marks: { into => "keep", gone => "go" },
          reason: (RULES[rule] if rule),
          changes: [ "#{name}, #{articles}, counts as #{other} from now on.", "Its name still finds it." ],
          undo: "Can be undone. Both records are kept, so they can be taken apart again.", back: true }
      end

      def alias_entity
        id   = result[:entity]
        name = name_of(id)
        { verdict: "note", title: "Note that #{name} is also called #{arguments[:alias_text]}", marks: { id => "note" },
          changes: [ "#{name} gets another spelling. The two records stay apart." ],
          undo: "Nothing is lost. The spelling itself stays.", back: false }
      end

      def keep_entities_separate
        { verdict: "keep", title: "Keep them apart: they are different things", reason: arguments[:reason], marks: {},
          changes: [ "HTM notes that #{@names.values.join(" and ")} are not the same, and does not ask again." ],
          undo: "Nothing is lost. The note itself stays.", back: false }
      end

      def add_profile_entry
        { verdict: "change", title: "Add a line to the profile", text: arguments[:content], marks: {}, changes: [ "Kind of entry: #{arguments[:kind]}." ],
          undo: "The line can be removed from the profile later.", back: false }
      end

      def edit_profile_entry
        { verdict: "change", title: "Correct a line of the profile", text: arguments[:content], marks: {}, changes: [ "The old wording is replaced." ],
          undo: "This cannot be undone here.", back: false }
      end

      def remove_profile_entry
        { verdict: "change", title: "Remove a line from the profile", reason: arguments[:reason], marks: {}, changes: [ "Removed: “#{result[:content]}”" ],
          undo: "Can be undone.", back: true }
      end
    end
  end
end
