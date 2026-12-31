# Nothing that the Tab key stops at stands inside a link or a button. A screen reader says such a thing twice or not
# at all, a click on it does two things, and HTML forbids it. A helper that gives an element a tooltip makes it a stop
# of the Tab key (TipsHelper#tipped) and cannot see what the element will stand in; so every page that a test of a
# controller renders is looked at here.
module NestedStops
  HOLDERS = %w[a[href] button].freeze
  STOPS   = [ "a[href]", "button", "input:not([type=hidden])", "select", "textarea", "summary", "[tabindex]:not([tabindex='-1'])" ].freeze
  NESTED  = HOLDERS.product(STOPS).map { |holder, stop| "#{holder} #{stop}" }.join(", ").freeze

  # @param html [String] a page, or a part of one
  # @return [Array<String>] each stop of the Tab key that stands in a link or a button, with what holds it
  def self.in(html)
    Nokogiri::HTML5(html).css(NESTED).map do |stop|
      holder = stop.ancestors.find { it.name == "button" || (it.name == "a" && it["href"]) }
      "#{opening(stop)} in #{opening(holder)}"
    end
  end

  def self.opening(node) = node.to_html[/\A<[^>]*>/].to_s.truncate(160)

  # Every request of an integration test: what comes back as a page is looked at
  def process(...)
    super.tap do
      next unless response.media_type == "text/html" && response.body.present?

      assert_empty NestedStops.in(response.body), "#{request.method} #{request.fullpath}: a stop of the Tab key stands in a link or a button. With tipped(…) say reach: false"
    end
  end
end
