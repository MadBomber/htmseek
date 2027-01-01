# frozen_string_literal: true

require_relative "apart"

module Htmseek
  module Memory
    # No value of a facet, as one of the values that HTM is asked for: { "room" => [ "hall", Lacking.of("room") ] }
    # is what stands in the hall, and what has no room. HTM joins what is asked of two keys by "and" only, and
    # what a memory lacks is under a key of its own (Core::LACKS).
    module Lacking
      # @param key [String] of a facet
      # @return [Hash] what the metadata of a memory without a value of it contain. No facet has a Hash for a value,
      #   so it is none of them; and HTM's cache knows it again
      def self.of(key) = { Core::LACKS.key => [ key.to_s ] }

      # Goes before HTM::SqlBuilder: what the metadata of a memory may contain to have a value
      module Asked
        def metadata_documents(key, value) = value == Lacking.of(key) ? [ value ] : super
      end

      # An HTM that has renamed it would find nothing for "none" without a word, so the application does not start with it
      #
      # @param target [Module] of HTM
      # @return [void]
      def self.before(target)
        target.prepend(Asked)
        gone = Apart.lost(target, Asked)
        raise "HTM no longer has #{gone.join(", ")} in #{target.inspect}. This HTMseek does not go with this HTM: see lib/htmseek/memory/lacking.rb." if gone.any?
      end

      before(HTM::SqlBuilder.singleton_class)
    end
  end
end
