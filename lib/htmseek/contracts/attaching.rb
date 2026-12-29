# frozen_string_literal: true

module Htmseek
  module Contracts
    # Makes what a source is told when it is attached to a collection
    module Attaching
      # The settings are the defaults of the source's kind, with the given ones in their
      # place. Which kind that is, only a source can say. So the test's own source is
      # made once more to be asked, unless the test calls this from elsewhere.
      #
      # @param where [String]
      # @param settings [Hash{String => Object}] that are not to be the defaults
      # @return [Attached]
      def attached(where:, settings: {}) = Attached.new(id: 1, name: self.class.name, where:, settings: { **default_settings, **settings })

      # @return [Hash{String => Object}] key => default; empty while the source is made that is asked for its kind
      def default_settings
        return @default_settings.to_h if defined?(@default_settings)

        @default_settings = nil
        @default_settings = Attaching.defaults(source.class.about.kind)
      end

      # @param kind [String]
      # @return [Hash{String => Object}] what the plugin's files say, whatever this installation has set
      def self.defaults(kind)
        section = Htmseek.registry.settings.find { it.name == kind }
        section ? section.keys.to_h { [ it.key, it.default ] } : {}
      end
    end
  end
end
