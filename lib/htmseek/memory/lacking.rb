# frozen_string_literal: true

module Htmseek
  module Memory
    # No value of a facet, as one of the values that HTM is asked for: { "room" => [ "hall", Lacking.of("room") ] }
    # is what stands in the hall, and what has no room. What a memory lacks is under a key of its own (Core::LACKS).
    module Lacking
      # @param key [String] of a facet
      # @return [HTM::MetadataMatch] what the metadata of a memory without a value of it contain
      def self.of(key) = HTM::MetadataMatch.of(Core::LACKS.key => [ [ key.to_s ] ])
    end
  end
end
