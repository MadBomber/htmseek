# frozen_string_literal: true

module Htmseek
  module Memory
    # Brings back the memories of versions that were forgotten. HTM has one memory
    # for a text; when another has the text now, the piece gets that one. What a
    # caretaker has merged or replaced stays so.
    class Revival
      # @param versions [Sequel::Dataset]
      def initialize(versions)
        @pieces = ::Piece.where(version_id: versions.select(:id))
        @gone   = HTM::Models::Node.deleted.where(id: @pieces.select(:node_id))
      end

      # @param htm [HTM]
      # @return [void]
      def call(htm)
        replace
        @gone.unretired.select_map(:id).each { htm.restore(it) }
      end

      private

      # Those whose text is that of another memory now
      def replace
        now = HTM::Models::Node.where(content_hash: @gone.select(:content_hash)).as_hash(:content_hash, :id)
        @gone.where(content_hash: now.keys).select_map(%i[id content_hash]).each { |node_id, text| @pieces.where(node_id:).update(node_id: now[text]) }
      end
    end
  end
end
