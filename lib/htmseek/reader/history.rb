# frozen_string_literal: true

module Htmseek
  class Reader
    # What was read of a document over time. The views show the current text; the
    # former ones stay in the versions.
    class History
      # @param document [::Document]
      def initialize(document)
        @document = document
      end

      # @return [Hash] sources: names, versions: the newest first, notes: what was left out of it
      def to_h
        { id: @document.id, sources: @document.sources_dataset.where(gone_at: nil).order(:name).select_map(:name), versions: versions.map { brief(it) },
          notes: @document.facet_notes }
      end

      # @param number [Integer]
      # @return [Hash, nil] with its text:
      def version(number)
        found = @document.versions_dataset.first(number:) or return
        { **brief(found), text: found.text }
      end

      private

      def versions = @document.versions_dataset.reverse(:number).all

      # state: current, former, or new: it was read, and is on its way into the memory
      def brief(version)
        { number: version.number, read_at: version.fetched_at.iso8601, state: state(version), characters: version.text.size }
      end

      def state(version)
        return "current" if version.current

        version.number > current ? "new" : "former"
      end

      def current = @current ||= @document.current_version&.number.to_i
    end
  end
end
