# frozen_string_literal: true

module Htmseek
  # Two plugins that do not go together, or one that is not made as it must be
  class PluginError < StandardError; end

  # A source, or what an enricher asks, cannot be reached now: try the whole reading again later
  class Unavailable < StandardError; end

  # This one document no longer exists where it was
  class Gone < StandardError; end

  # There is nothing to keep in this one document, such as a scan without text. The
  # message is the reason, for people: raise Skip, "no text in it".
  # Until step 6.2 is done it fails the document, as any other error does.
  class Skip < StandardError
    # @param reason [String]
    def initialize(reason = "there is nothing here to keep") = super
  end
end
