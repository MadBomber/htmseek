# frozen_string_literal: true

module Htmseek
  # Two plugins that do not go together, or one that is not made as it must be
  class PluginError < StandardError; end

  # A source, or what an enricher asks, cannot be reached now: try the whole reading again later
  class Unavailable < StandardError; end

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
