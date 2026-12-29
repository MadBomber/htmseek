# frozen_string_literal: true

module Htmseek
  module Http
    # What a server gave with an answer to know it again by: ETag and Last-Modified.
    # As a note, a source gives it to the core and gets it back at its next reading
    module Marks
      ASKED = { "etag" => "If-None-Match", "modified" => "If-Modified-Since" }.freeze

      module_function

      # @param reply [Reply]
      # @return [Hash{String => String}, nil] nil when there are none, or they are too long for a note
      def of(reply)
        etag, modified = reply.headers.values_at("etag", "last-modified")
        marks = { "etag" => etag, "modified" => modified }.compact
        return if marks.empty?

        note = { "address" => reply.address, **marks }
        note if Note.problems(note).empty?
      end

      # @param note [Object, nil] as .of gave it; anything else counts as none
      # @return [String, nil] what it is of
      def address(note) = (note["address"] if note.is_a?(Hash))

      # @param note [Hash]
      # @return [Hash{String => String}]
      def headers(note) = note.slice(*ASKED.keys).select { |_, mark| mark.is_a?(String) }.transform_keys(ASKED)
    end
  end
end
