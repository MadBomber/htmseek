# frozen_string_literal: true

module Htmseek
  module Contracts
    # Reads a source as the application does, again and again, and tells what came of
    # it. No model is asked. The test needs the application and its database:
    #
    #   class ShelfReadingTest < ActiveSupport::TestCase   # require "test_helper"
    #     include Htmseek::Contracts::Reading
    #
    #     test "an edited book is changed" do
    #       first, second = read_twice(source) { edit! }
    #       assert_equal [ 2, 1 ], [ first.added, second.changed ]
    #     end
    #   end
    #
    # The source is made as for Contracts::Source, whose attached(where:, settings:) is
    # here too. Its settings count as those of the attached source, as far as one source
    # may have them: "limit", or "when_deleted" => "forget".
    module Reading
      # What one reading came to
      #
      # state   - "finished", or "failed" with the error, as when the source is down or its place is none. A
      #           reading that broke off keeps what it had stored, twenty documents at a time, and loses nothing
      # found, added, changed, gone, left_over, skipped, failed - how many documents
      # held    - whether so much was missing that nothing was taken for gone
      # keys    - Array of the keys of all documents that the collection has now, but for forgotten ones
      # missing - Array of the keys that a person is asked about, whether they are gone
      # refused - Hash: key => [ what, reason ] of what was listed and is not taken. what is "skip", "withdrawn",
      #           "gone", "failed" or, for an entry in doubt, "doubt"
      Came = Data.define(:state, :found, :added, :changed, :gone, :left_over, :skipped, :failed, :held, :error, :keys, :missing, :refused) do
        # @param row [::Reading]
        # @param about [Hash] keys:, missing: and refused:
        # @return [Came]
        def self.of(row, **about) = new(**about, **row.values.slice(*members))
      end

      include Attaching

      # @param source [Htmseek::Source]
      # @yield between the two: change what the source reads
      # @return [Array(Came, Came)]
      def read_twice(source) = read_in_turn(source, -> { yield })

      # @param source [Htmseek::Source]
      # @param changes [Array<#call>] done one after the other, with a reading after each
      # @return [Array<Came>] of the reading before all changes, and of those after each
      def read_in_turn(source, *changes)
        attachment = ReadingAttachment.new(source)
        [ -> { }, *changes ].map { |change| change.call.then { attachment.read } }
      end
    end
  end
end
