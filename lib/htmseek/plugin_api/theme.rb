# frozen_string_literal: true

module Htmseek
  # How the application looks
  #
  # name    - what the page's data-theme says: "dark"
  # scheme  - :light or :dark, for what the browser draws itself
  # tokens  - Hash: each of TOKENS => "#rrggbb"
  # palette - Array of eight colours for kinds of name, --c1 to --c8
  class Theme < Value.define(:name, :title, :scheme, :tokens, :palette)
    TOKENS = %w[field panel raised hover line line-strong ink ink-2 ink-3 document entity tag proposition robot
                good warn bad link ramp-1 ramp-2 ramp-3 ramp-4 ramp-5 ramp-6 ramp-7].freeze
    SCHEMES = %i[light dark].freeze
    PALETTE = 8
    TEXT    = 4.5 # the least contrast of ink on the field
    MARKS   = 3.0 # and of a palette colour on a panel

    # @param themes [Array<Theme>]
    # @return [String] the style sheet that holds them all
    def self.css(themes) = themes.map(&:css).join("\n")

    # @return [Hash{String => String}] every colour name => its value
    def colours = tokens.merge(palette.each_with_index.to_h { |colour, i| [ "c#{i + 1}", colour ] })

    # @return [String] its block of the style sheet
    # @raise [PluginError] when a name or a value is none: nothing else may get into a style sheet
    def css
      wrong = value_problems
      raise PluginError, "The theme #{name.inspect}: #{wrong.join("; ")}" if wrong.any?

      <<~CSS
        [data-theme="#{name}"] {
          color-scheme: #{scheme};
        #{colours.map { |colour, value| "  --#{colour}: #{value};" }.join("\n")}
        }
      CSS
    end

    # @return [Array<String>] what is wrong, in words. Contrast is measured only when every value is there.
    def problems = value_problems.then { it.empty? ? contrast_problems : it }

    # @return [Array<String>] missing, unknown or impossible values
    def value_problems
      names = tokens.keys
      [ *("name must be lower case letters, digits and -" unless name.to_s.match?(/\A[a-z][a-z0-9-]*\z/)),
        *("title is empty" if title.to_s.strip.empty?),
        *("scheme must be light or dark" unless SCHEMES.include?(scheme)),
        *(TOKENS - names).map { "has no value for #{it}" },
        *(names - TOKENS).map { "has the unknown colour name #{it}" },
        *("palette must be #{PALETTE} different colours" unless palette.map { it.to_s.downcase }.uniq.size == PALETTE && palette.size == PALETTE),
        *colours.filter_map { |colour, value| "#{colour} is #{value.inspect}, not a colour such as #1f74d1" unless Contrast::HEX.match?(value.to_s) } ]
    end

    # @return [Array<String>] what cannot be told from its background
    def contrast_problems
      field, panel, ink = tokens.values_at("field", "panel", "ink")
      [ *faint("ink", ink, "field", field, TEXT),
        *palette.each_with_index.filter_map { |colour, i| faint("c#{i + 1}", colour, "panel", panel, MARKS) } ]
    end

    private

    def faint(name, colour, ground_name, ground, least)
      ratio = Contrast.ratio(colour, ground)
      "#{name} on #{ground_name} has a contrast of #{ratio.floor(2)}, less than #{least}" if ratio < least
    end
  end
end
