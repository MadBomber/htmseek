# frozen_string_literal: true

require "base64"
require "json"

module Htmseek
  module Export
    # The scripts of a page that has no server to fetch them from: each as an address that holds its text, in an
    # import map. A script in such an address cannot say "./scene.js", for it is in no folder, so every import gets
    # the name that the map has
    class Scripts
      ROOT    = File.expand_path("../../..", __dir__)
      OWN     = File.join(ROOT, "public/js")
      VENDOR  = File.join(ROOT, "vendor/javascript")
      ENTRY   = "graph/alone.js"
      # Those of others, by the names in config/importmap.rb
      NAMED   = %w[3d-force-graph float-tooltip].freeze
      IMPORTS = /(?<before>\bfrom\s*|\bimport\s*\(?\s*)(?<quote>["'])(?<name>\.{1,2}\/[\w.\/-]+\.js|#{Regexp.union(NAMED)})\k<quote>/

      # @param entry [String] a script of public/js
      def initialize(entry = ENTRY)
        @entry = File.join(OWN, entry)
      end

      # @return [String] what the page imports
      def entry = name_of(@entry)

      # @return [String] the import map, as JSON that can stand in a script element
      def to_s = @to_s ||= JSON.generate(imports: texts.transform_values { "data:text/javascript;base64,#{Base64.strict_encode64(it)}" })

      # @return [Hash{String => String}] name => text, of the entry and of all that it leads to
      def texts
        @texts ||= {}.tap do |found|
          waiting = [ @entry ]
          while (path = waiting.shift)
            next if found.key?(name_of(path))

            found[name_of(path)] = named(path) { waiting << it }
          end
        end
      end

      private

      # @yieldparam path [String] of each script that it imports
      # @return [String] the script, with the names of the map
      def named(path)
        File.read(path).gsub(IMPORTS) do
          match = Regexp.last_match
          found = match[:name].start_with?(".") ? File.expand_path(match[:name], File.dirname(path)) : File.join(VENDOR, "#{match[:name]}.js")
          yield found
          "#{match[:before]}#{match[:quote]}#{name_of(found)}#{match[:quote]}"
        end
      end

      def name_of(path) = "htmseek/#{path.delete_prefix("#{OWN}/").delete_prefix("#{VENDOR}/")}"
    end
  end
end
