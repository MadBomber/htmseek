# The picture of the Graph tab, for a browser test. It is a canvas, so nobody can ask it what it shows: it says of
# itself what a test needs (data- of .picture), and each name that is written says where on it its point is.
module Pictured
  PICTURE = ".graph .picture".freeze
  # The tooltip that follows the pointer (public/js/tips/following.js)
  FOLLOWS = "body > .float-tooltip-kap".freeze

  private
    # The layout has come to rest and a frame is drawn
    def drawn = assert_selector("#{PICTURE}.ready[data-state=settled]", wait: BrowserTest::SLOW)

    # Nothing is drawn any more
    def rested = assert_selector("#{PICTURE}[data-awake=false]", wait: BrowserTest::SLOW)

    # Moves the pointer onto a point of the picture: one whose name is written, and that no other point is in front of
    #
    # @param names [String] a selector of names, of which the first that can be pointed at is taken
    # @return [Integer] which point it is
    def point_at(names)
      picture = find(PICTURE)
      width, height = picture.native.size.then { [ it.width, it.height ] }
      found = all("#{PICTURE} .names #{names}:not(.off)", minimum: 1).map { [ it["data-point"], it["data-x"].to_i, it["data-y"].to_i ] }.find do |point, x, y|
        page.driver.browser.action.move_to(picture.native, x - width / 2, y - height / 2).perform
        has_selector?("#{PICTURE}[data-over='#{point}']", wait: 2)
      end
      assert found, "no point of #{names} can be pointed at"
      found.first.to_i
    end
end
