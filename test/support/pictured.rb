# The picture of the Graph tab, for a browser test. It is a canvas, so nobody can ask it what it shows: it says of
# itself what a test needs (data- of .picture), and each name that is written says where on it its point is.
# What it says of itself is no proof that it was drawn: for that there are the objects of the scene, which the library
# leaves at window.scene, the calls to WebGL and the pixels of a screenshot.
module Pictured
  PICTURE = ".graph .picture".freeze
  # The tooltip that follows the pointer (public/js/tips/following.js)
  FOLLOWS = "body > .float-tooltip-kap".freeze

  # The objects that the library made of the points, the lines and the heads of the arrows, and the colours of the points:
  # [[token, colour]], once each
  MADE = <<~'JS'.freeze
    (() => {
      const made = { points: 0, lines: 0, heads: 0, colours: [] }, colours = new Set();
      window.scene.traverse(one => {
        if (one.__graphObjType === 'node') { made.points++; colours.add(one.material.token + ' #' + one.material.color.getHexString()); }
        if (one.__graphObjType === 'link') made.lines++;
        if (one.__linkThreeObjType === 'arrow' && one.visible) made.heads++;
      });
      return { ...made, colours: [...colours].map(it => it.split(' ')) };
    })()
  JS

  # Keeps the camera of each frame at window.camera. The library calls what stands at the scene after it has drawn
  KEEP_CAMERA = <<~'JS'.freeze
    const after = window.scene.onAfterRender;
    window.scene.onAfterRender = function (renderer, scene, camera) { window.camera = camera; return after.apply(this, arguments); };
  JS

  # Where the rims of a point are in the picture: [left, right, bottom, top], from -1 to 1 when all of it is inside
  RIMS = <<~'JS'.freeze
    (number => {
      let ball = null;
      window.scene.traverse(one => { if (one.__graphObjType === 'node' && one.__data.id === number) ball = one; });
      const { elements } = window.camera.matrixWorld, rim = (from, by) => {
        const at = ball.position.clone();
        at.x += elements[from] * ball.scale.x * by; at.y += elements[from + 1] * ball.scale.x * by; at.z += elements[from + 2] * ball.scale.x * by;
        return at.project(window.camera);
      };
      return [rim(0, -1).x, rim(0, 1).x, rim(4, -1).y, rim(4, 1).y];
    })
  JS

  # The colour that most of a screenshot has, as [red, green, blue]
  MOST_OF = <<~'JS'.freeze
    const [png, done] = arguments;
    createImageBitmap(new Blob([Uint8Array.from(atob(png), it => it.charCodeAt(0))])).then(image => {
      const canvas = new OffscreenCanvas(image.width, image.height), on = canvas.getContext('2d'), times = new Map();
      on.drawImage(image, 0, 0);
      const { data } = on.getImageData(0, 0, image.width, image.height);
      for (let i = 0; i < data.length; i += 4) { const colour = data.slice(i, i + 3).join(' '); times.set(colour, (times.get(colour) || 0) + 1); }
      done([...times].sort((a, b) => b[1] - a[1])[0][0].split(' ').map(Number));
    });
  JS

  private
    # @return [Hash] points:, lines:, heads: and colours: of the scene that is there
    def made = page.evaluate_script(MADE).transform_keys(&:to_sym)

    # From now on the camera can be asked for, see #rims and #view_from
    def keep_camera = page.execute_script(KEEP_CAMERA)

    # @return [Array<Float>] see RIMS
    def rims(point) = page.evaluate_script("#{RIMS}(#{point})")

    # @return [Array<Float>] where the camera stands
    def view_from = page.evaluate_script("window.camera.position.toArray()")

    # @return [String] the colour that the field of the picture has on the screen: "#0e1522"
    def field_seen
      format("#%02x%02x%02x", *page.driver.browser.execute_async_script(MOST_OF, find(PICTURE).native.screenshot_as(:base64)))
    end

    # Counts from now on what is asked of WebGL to be drawn, see #drawn_since
    def count_drawing
      page.execute_script(<<~JS)
        const gl = document.querySelector('#{PICTURE} canvas').getContext('webgl2'), draw = gl.drawElements;
        window.drawn = 0;
        gl.drawElements = function (...given) { window.drawn++; return draw.apply(this, given); };
      JS
    end

    # @return [Integer] how many things were drawn in so many seconds
    def drawn_within(seconds)
      page.execute_script("window.drawn = 0")
      sleep seconds
      page.evaluate_script("window.drawn")
    end

    # @return [Array<Integer>] where a point whose name is written is in the window
    def place_of(point)
      page.evaluate_script(<<~JS).map(&:round)
        (() => {
          const frame = document.querySelector('#{PICTURE}').getBoundingClientRect(), { x, y } = document.querySelector('#{PICTURE} .name[data-point="#{point}"]:not(.off)').dataset;
          return [frame.left + Number(x), frame.top + Number(y)];
        })()
      JS
    end

    # Takes the pointer of the mouse off the picture
    def pointer_away
      page.driver.browser.execute_cdp("Input.dispatchMouseEvent", type: "mouseMoved", x: 1, y: 1)
      assert_selector "#{PICTURE}[data-over='-1']"
    end

    # A finger goes down at the first place, over the others, and up
    #
    # @param places [Array<Array<Integer>>] x and y in the window
    # @param held [Numeric] seconds before it moves or is lifted
    def finger(*places, held: 0)
      touch = ->(type, *at) { page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type:, touchPoints: at.map { |x, y| { x:, y: } }) }
      touch.("touchStart", places.first)
      sleep held
      places.drop(1).each { touch.("touchMove", it) && sleep(0.016) }
      touch.("touchEnd")
    end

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
      # Places in the window: from an element Selenium counts from the middle of what is seen of it, and on a phone the picture
      # goes on below the window
      frame = picture.native.rect
      left, top, bottom = frame.x - page.evaluate_script("scrollX"), frame.y - page.evaluate_script("scrollY"), page.evaluate_script("innerHeight")
      found = all("#{PICTURE} .names #{names}:not(.off)", minimum: 1).map { [ it["data-point"], it["data-x"].to_i, it["data-y"].to_i ] }.find do |point, x, y|
        next if top + y >= bottom

        page.driver.browser.action.move_to_location((left + x).round, (top + y).round).perform
        has_selector?("#{PICTURE}[data-over='#{point}']", wait: 2)
      end
      assert found, "no point of #{names} can be pointed at"
      found.first.to_i
    end
end
