# frozen_string_literal: true

module Htmseek
  # Two plugins that do not go together, or one that is not made as it must be
  class PluginError < StandardError; end

  # An error that may say how long the place wants to be left alone. One that was raised while
  # another was rescued says what that one said, so that nobody has to hand it on
  module Later
    # @param message [String, nil]
    # @param wait [Numeric, nil] seconds; nil: nothing was said
    def initialize(message = nil, wait: nil)
      super(message)
      @wait = wait
    end

    # @return [Numeric, nil] seconds from when it was raised
    def wait = @wait || (cause.wait if cause.is_a?(Later))
  end

  # A source, or what an enricher asks, cannot be reached now: try the whole reading again later.
  # raise Unavailable.new("It is closed for an hour", wait: 3600) when the place says for how long
  class Unavailable < StandardError
    include Later
  end

  # This one document no longer exists where it was
  class Gone < StandardError; end

  # Nothing is taken of this one document, such as a scan without text. The message is
  # the reason, for people: raise Skip, "no text in it". It is not asked for again until
  # its stamp is another.
  #
  # When the document was read before, there are two cases. It keeps its text, unless
  # the source says that there is nothing any more, as in a note that was emptied:
  # raise Skip.new("it is empty now", keep: false). Then it counts as deleted there.
  class Skip < StandardError
    # @param reason [String]
    # @param keep [Boolean] whether what was read of it before still stands
    # @raise [ArgumentError] when keep is neither true nor false
    def initialize(reason = "there is nothing here to keep", keep: true)
      raise ArgumentError, "keep must be true or false, not #{keep.inspect}" unless [ true, false ].include?(keep)

      @keep = keep
      super(reason)
    end

    def keep? = @keep
  end
end
