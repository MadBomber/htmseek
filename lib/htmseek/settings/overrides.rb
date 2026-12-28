# frozen_string_literal: true

module Htmseek
  module Settings
    # The values that one attached source has of its own
    module Overrides
      module_function

      # What a form gives, put into what the source has. An empty field gives the
      # setting back to the installation. What cannot be a value stays as it was
      # typed, for the validation of the source to say so.
      #
      # @param section [Section] of the source's kind
      # @param current [Hash] what the source has
      # @param given [Hash{String => Object}] key => what the field holds
      # @return [Hash{String => Object}]
      def merge(section, current, given)
        own = current.dup
        section.keys.select { it.per_source && given.key?(it.key) }.each do |definition|
          key  = definition.key
          text = given[key].to_s
          text.empty? ? own.delete(key) : own[key] = typed(definition, text)
        end
        own
      end

      # @return [Object] the typed value, or the text when it is none
      def typed(definition, text)
        definition.cast(text)
      rescue Invalid
        text
      end

      # A plugin that was updated may no longer let a source have a key of its
      # own. What it holds of that is not read, stops nothing, and goes when the
      # source's values are next saved.
      #
      # @param section [Section]
      # @param current [Hash] what the source has
      # @return [Hash] what a source may have of its own
      def kept(section, current) = current.select { |key, _| section.setting(key)&.per_source }

      # @param section [Section]
      # @param given [Hash] what somebody gives the source now
      # @return [Array<String>] why that cannot be, in words
      def problems(section, given)
        kept(section, given).filter_map { |key, value| problem(section.setting(key), value) }
      end

      # @return [String, nil]
      def problem(definition, value)
        definition.cast(value)
        nil
      rescue Invalid => e
        e.message
      end
    end
  end
end
