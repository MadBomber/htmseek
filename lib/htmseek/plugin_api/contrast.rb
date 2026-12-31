# frozen_string_literal: true

module Htmseek
  # How far apart two colours are to the eye, as WCAG 2 measures it
  module Contrast
    HEX     = /\A#\h{6}\z/
    WEIGHTS = [ 0.2126, 0.7152, 0.0722 ].freeze

    module_function

    # @param one [String] "#rrggbb"
    # @param other [String] "#rrggbb"
    # @return [Float] 1.0 for the same colour, to 21.0 for black and white
    def ratio(one, other)
      darker, lighter = [ luminance(one), luminance(other) ].minmax
      (lighter + 0.05) / (darker + 0.05)
    end

    # @param colour [String] "#rrggbb"
    # @return [Float] 0.0 for black to 1.0 for white
    def luminance(colour)
      colour.delete_prefix("#").scan(/../).zip(WEIGHTS).sum { |channel, weight| linear(channel.hex / 255.0) * weight }
    end

    # @param channel [Float] as sRGB writes it, 0 to 1
    # @return [Float] as light
    def linear(channel) = channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
  end
end
