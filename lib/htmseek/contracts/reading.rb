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
      # state - "finished", or "failed" with the error, as when the source is down
      # keys  - Array of the keys of all documents that the collection has now, but for forgotten ones
      Came = Data.define(:state, :found, :added, :changed, :gone, :left_over, :skipped, :failed, :held, :error, :keys) do
        # @param row [::Reading]
        # @param keys [Array<String>]
        # @return [Came]
        def self.of(row, keys) = new(keys:, **row.values.slice(*members))
      end

      # A source that is attached to a new collection of its own
      class Attachment
        # @param source [Htmseek::Source]
        def initialize(source)
          @attached = source.attached
          @reader   = source.class
        end

        # @return [Came] of a reading now
        def read
          reading = row.add_reading({})
          carry_out(reading)
          store_what_waits
          Came.of(reading.refresh, keys)
        end

        # @yield between the two
        # @return [Array(Came, Came)]
        def read_twice
          first = read
          yield
          [ first, read ]
        end

        private

        # @return [::Source] as the application has it
        def row
          @row ||= begin
            home = ::Collection.create(name: "Contract #{SecureRandom.hex(4)}", domain: "general", public: true)
            ::Source.create(collection_id: home.id, kind:, name: @attached.name, where: @attached.where, every_hours: 24, overrides: own_settings)
          end
        end

        def kind = @reader.about.kind

        # A setting that nobody could save, such as no wait at all, is only the reader's
        def own_settings
          section   = Htmseek::Settings.find(kind)
          overrides = Htmseek::Settings::Overrides
          overrides.kept(section, @attached.settings).reject { |key, value| overrides.problem(section.setting(key), value) }
        end

        # The class is the test's, which may have a client of its own
        def carry_out(reading)
          reading.start
          reader = @reader.new(@attached.with(id: row.id, last_read_at: row.last_read_at))
          reading.take(reader.list, reader:)
        rescue Unavailable => e
          reading.fail_with(e.message)
        end

        def store_what_waits
          HTM::JobAdapter.stub(:enqueue, nil) do
            HTM::JobAdapter.stub(:enqueue_parallel, nil) do
              Htmseek::Memory::Steps.stub(:request, 0) { row.documents_dataset.live.waiting.all.each(&:import) }
            end
          end
        end

        def keys = ::Document.live.where(collection_id: row.collection_id).select_order_map(:key)
      end

      include Attaching

      # @param source [Htmseek::Source]
      # @yield between the two: change what the source reads
      # @return [Array(Came, Came)]
      def read_twice(source, &)
        Attachment.new(source).read_twice(&)
      end
    end
  end
end
