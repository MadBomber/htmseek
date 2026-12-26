# Server-sent events, for what takes the models a while
module EventStream
  extend ActiveSupport::Concern
  include ActionController::Live

  # Whoever was listening is gone
  GONE = [ ActionController::Live::ClientDisconnected, IOError, SystemCallError ].freeze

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
      logger.error "#{e.class}: #{e.message}\n#{e.backtrace.first(5).join("\n")}"
      send_event(:failure, { error: authenticated? ? "#{e.class}: #{e.message}" : "Something went wrong here." })
    ensure
      response.stream.close
    end

    def open_stream
      response.headers["Content-Type"]      = "text/event-stream"
      response.headers["Cache-Control"]     = "no-cache"
      response.headers["X-Accel-Buffering"] = "no"
      response.headers["Last-Modified"]     = Time.now.httpdate # else Rack::ETag reads it to the end first
    end

    def send_event(name, payload = {}) = response.stream.write("event: #{name}\ndata: #{JSON.generate(payload)}\n\n")
    # A comment: it fails when nobody is connected any more
    def send_beat = response.stream.write(": still here\n\n")
end
