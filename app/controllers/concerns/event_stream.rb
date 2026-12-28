# Server-sent events, for what takes the models a while. For controllers under Api::BaseController.
module EventStream
  extend ActiveSupport::Concern
  include ActionController::Live

  # Whoever was listening is gone
  GONE = [ ActionController::Live::ClientDisconnected, IOError, SystemCallError ].freeze

  # Last-Modified comes with them, else Rack::ETag reads the stream to its end first
  HEADERS = { "Content-Type" => "text/event-stream", "Cache-Control" => "no-cache", "X-Accel-Buffering" => "no" }.freeze

  private
    # The block gets a proc to send an event: send.(:name, hash). An error in the
    # block becomes the event "failure".
    def events
      open_stream
      yield method(:send_event)
      send_event(:done)
    rescue *GONE
      nil
    rescue StandardError => e
      report = ErrorReport.new(e)
      logger.error report.with_backtrace(5)
      send_event(:failure, { error: explain(report) })
    ensure
      response.stream.close
    end

    def open_stream
      { **HEADERS, "Last-Modified" => Time.now.httpdate }.each { |name, value| response.headers[name] = value }
    end

    def send_event(name, payload = {}) = response.stream.write("event: #{name}\ndata: #{JSON.generate(payload)}\n\n")

    # A comment: it fails when nobody is connected any more
    def send_beat = response.stream.write(": still here\n\n")

    # For something that tells what it does, and gives a :beat while there is nothing to tell
    #
    # @param send [#call] from events
    # @return [Proc]
    def relay(send) = proc { |name, payload| name == :beat ? send_beat : send.call(name, payload) }
end
