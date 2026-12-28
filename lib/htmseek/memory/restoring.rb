# frozen_string_literal: true

module Htmseek
  module Memory
    # The part of Store that brings a forgotten document back
    module Restoring
      # Takes back .forget
      #
      # @param document [::Document]
      # @param by [String] an email, or "source:<id>", which cannot bring back what a person forgot
      # @return [void]
      def restore(document, by: "")
        change do
          since = document.this.get(:forgotten_at)
          next unless document.take_back(by)

          revive(document.versions_dataset.where(current: true))
          Annotation.new(document).call
          begin_again(document, since)
          ::HtmseekRecord.after_commit { @collection.within { finish(document) } }
        end
      end

      private

      # A job that was at work while the document was forgotten says nothing about it: it may have failed
      # because the memory was gone, or have ended without doing anything
      #
      # @param since [Time] when it was forgotten
      def begin_again(document, since)
        node_ids = ::Pipeline::Memories.of(document.this).select_map(:node_id)
        HTM.db[:step_failures].where(node_id: node_ids).where { failed_at >= since }.delete
        Relations.anew(node_ids)
      end
    end
  end
end
