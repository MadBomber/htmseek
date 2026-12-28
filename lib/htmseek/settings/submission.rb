# frozen_string_literal: true

module Htmseek
  module Settings
    # What the form of one section sends, read
    #
    # changes  - Hash: key => typed value, of what differs from what holds now
    # problems - Hash: key => why it cannot be, in words
    class Submission < Data.define(:changes, :problems)
      # @return [String] what saving the changes comes to
      def summary = changes.empty? ? "Nothing was changed." : "Saved: #{changes.keys.join(", ")}."

      # Only what the person changed: the page sends every field, with what it
      # showed in each. A field left as it was is not read, so that a page shown a
      # while ago does not write back what somebody else has changed since. What
      # holds already is not saved again, so that it goes on following its default.
      #
      # @param section [Section]
      # @param given [Hash{String => String}] key => what the field holds
      # @param layers [Layers] of the section
      # @param was [Hash{String => String}] key => what the field held when it was shown
      # @return [Submission]
      def self.read(section, given, layers, was: {})
        changes = {}
        problems = {}
        touched(section, given, was).each do |definition|
          key  = definition.key
          text = given[key]
          typed = definition.cast(text)
          changes[key] = typed unless typed == current(definition, layers)
        rescue Invalid => e
          problems[key] = e.message
        end
        new(changes:, problems:)
      end

      # @return [Array<Setting>] those whose field came and is not as it was shown
      def self.touched(section, given, was)
        section.keys.reject { |definition| as_shown?(given, was, definition.key) }
      end

      # @return [Boolean] also true of a field that did not come
      def self.as_shown?(given, was, key)
        text = given[key]
        text.nil? || text == was[key]
      end

      # @return [Object, nil] nil when the environment holds something impossible
      def self.current(definition, layers)
        layers.value(definition)
      rescue Invalid
        nil
      end
    end
  end
end
