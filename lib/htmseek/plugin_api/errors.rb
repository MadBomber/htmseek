# frozen_string_literal: true

module Htmseek
  # Two plugins that do not go together, or one that is not made as it must be
  class PluginError < StandardError; end

  # A source, or what an enricher asks, cannot be reached now: try the whole reading again later
  class Unavailable < StandardError; end

  # This one document no longer exists where it was
  class Gone < StandardError; end
end
