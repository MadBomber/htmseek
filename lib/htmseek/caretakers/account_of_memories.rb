# frozen_string_literal: true

module Htmseek
  module Caretakers
    # The part of Account about decisions on memories
    module AccountOfMemories
      def merge_nodes
        kept, dropped = result.values_at(:kept, :dropped)
        content = arguments[:content]&.strip # there only when it is a new wording (Rehearsal.tidy)
        count   = dropped.size
        { verdict: "change", title: "Keep one memory, fold in #{count == 1 ? "the other" : count}", text: content,
          marks: { kept => "keep", **dropped.to_h { [ it, "go" ] } },
          changes: [ "Kept: “#{name_of(kept)}”", *dropped.map { "Retired: “#{name_of(it)}”" },
                    "The kept memory takes over tags, entities and how often each was recalled.",
                    ("It gets the new wording, counts as inferred, and is embedded and tagged again." if content) ].compact,
          undo: "Only in part. The retired memory comes back, but the kept one keeps #{"its new wording and " if content}what it took over.", back: true }
      end

      def supersede_node
        gone, by = result.values_at(:superseded, :by)
        { verdict: "change", title: "Retire the memory that is out of date", reason: arguments[:reason], marks: { by => "keep", gone => "go" },
          changes: [ "Retired: “#{name_of(gone)}”", "It is recorded as replaced by: “#{name_of(by)}”" ],
          undo: "Can be undone. The retired memory comes back; its history keeps a note of this.", back: true }
      end

      def record_conflict
        ids = result[:conflict]
        { verdict: "note", title: "Note that these two contradict each other", reason: arguments[:reason],
          marks: ids.to_h { [ it, "note" ] },
          changes: [ "Both memories stay.", "A link says that they disagree: “#{name_of(ids.first)}” and “#{name_of(ids.last)}”" ],
          undo: "Nothing is lost. The link itself stays.", back: false }
      end

      def archive_nodes
        ids   = result[:archived]
        count = ids.size
        summary, confidence = arguments.values_at(:summary, :confidence)
        { verdict: "change", title: "Replace #{Words.plural(count, "memory", "memories")} with one digest", text: summary,
          marks: ids.to_h { [ it, "go" ] },
          changes: [ "The digest is stored as inferred#{", with confidence #{confidence}" if confidence}.",
                    "#{Words.plural(count, "memory is", "memories are")} retired and linked to it." ],
          undo: "Only in part. The memories come back; the digest has to be forgotten by hand.", back: true }
      end
    end
  end
end
