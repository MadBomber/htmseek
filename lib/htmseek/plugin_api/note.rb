# frozen_string_literal: true

require "json"

module Htmseek
  # What a source writes down about a document, to be given back at its next
  # reading, such as an ETag: any plain JSON value, and a small one
  module Note
    LIMIT = 2048 # bytes, as JSON

    module_function

    # @param note [Object, nil] nil: there is none
    # @return [Array<String>] why it cannot be kept, in words
    def problems(note)
      return [] if note.nil?
      return [ "has a note that is no plain JSON value" ] unless plain?(note)

      JSON.generate(note).bytesize > LIMIT ? [ "has a note of more than #{LIMIT} bytes" ] : []
    end

    # @param value [Object]
    # @return [Boolean] whether it comes back from JSON as it was
    def plain?(value)
      JSON.parse(JSON.generate(value)) == value
    rescue JSON::JSONError
      false
    end
  end
end
