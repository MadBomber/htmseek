# frozen_string_literal: true

module Htmseek
  module Contracts
    # A source that is attached to a new collection of its own, for Contracts::Reading
    class ReadingAttachment
      # @param source [Htmseek::Source]
      def initialize(source)
        @attached = source.attached
        @reader   = source.class
      end

      # @return [Reading::Came] of a reading now
      def read
        reading = row.add_reading({})
        without_models do
          carry_out(reading)
          row.documents_dataset.live.waiting.all.each(&:import)
        end
        Reading::Came.of(reading.refresh, keys:, missing:, refused:)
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

      # As the job does it, whose place is checked before every reading. The class is the test's,
      # which may have a client of its own
      def carry_out(reading)
        reading.start
        source  = row.refresh
        reader  = @reader.new(@attached.with(id: source.id, last_read_at: source.last_read_at))
        listing = source.budget.listing { source.check_place(@reader) || reader.list }
        reading.take(listing, reader:)
      rescue Unavailable => e
        reading.fail_with(e.message)
      end

      # A document that comes back, or is stored, asks for its steps
      def without_models(&)
        HTM::JobAdapter.stub(:enqueue, nil) do
          HTM::JobAdapter.stub(:enqueue_parallel, nil) { Htmseek::Memory::Steps.stub(:request, 0, &) }
        end
      end

      def keys = ::Document.live.where(collection_id: row.collection_id).select_order_map(:key)

      def missing
        question = row.refresh.held_reading
        question ? ::Document.where(id: question.missing.select(:document_id)).select_order_map(:key) : []
      end

      def refused = row.refusals_dataset.order(:key).select_map(%i[key what reason]).to_h { |key, *why| [ key, why ] }
    end
  end
end
