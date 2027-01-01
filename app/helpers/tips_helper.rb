# Tooltips that a large pointer does not cover. An element says what its tooltip is with data-tip, and
# public/js/tips/anchored.js shows it above the element, for the mouse and for the keyboard. A view never writes a
# title attribute: the browser puts that under the pointer's hot spot, where a large pointer covers it, and
# test/htmseek/no_title_test.rb fails for a new one. The scripts have a helper of the same name (public/js/tips.js).
module TipsHelper
  # What the Tab key comes to anyway
  REACHED = %i[a button input select textarea summary].freeze

  # An element with a tooltip.
  #
  #   tipped(:span, place) { place.truncate(40) }
  #   tipped(:time, "30 December 2026 16:25", "3 minutes ago", datetime: "2026-12-30T16:25:00Z")
  #
  # @param name [Symbol] of the element
  # @param tip [String, nil] what the tooltip says; with nothing the element has none
  # @param content [String, nil] what the element holds, unless a block gives it
  # @param reach [Boolean] whether the Tab key stops at it, so that the keyboard can ask as well. Only for what says
  #   the same somewhere the keyboard does come to
  # @param options [Hash] the element's attributes
  def tipped(name, tip, content = nil, reach: true, **options, &)
    tag.public_send(name, content, **tip_attributes(name, tip, options, reach:), &)
  end

  # @return [Hash] the attributes, with what the tooltip needs
  def tip_attributes(name, tip, options = {}, reach: true)
    return options if tip.blank?

    stop = reach && !REACHED.include?(name.to_sym) && !options.key?(:tabindex)
    options.merge(data: { **options[:data].to_h, tip: }, **(stop ? { tabindex: 0 } : {}))
  end
end
