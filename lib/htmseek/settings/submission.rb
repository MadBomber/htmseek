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

      # What holds already is not saved again: the page sends every field, and
      # what nobody changed must go on following its default.
      #
      # @param section [Section]
      # @param given [Hash{String => String}] key => what the field holds
      # @param layers [Layers] of the section
      # @return [Submission]
      def self.read(section, given, layers)
        changes = {}
        problems = {}
        section.keys.each do |definition|
          key  = definition.key
          text = given[key] or next
          typed = definition.cast(text)
          changes[key] = typed unless typed == current(definition, layers)
        rescue Invalid => e
          problems[key] = e.message
        end
        new(changes:, problems:)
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
