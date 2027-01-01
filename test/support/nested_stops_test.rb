require "test_helper"

# The check that every page of a controller's test goes through: see NestedStops
class NestedStopsTest < ActionDispatch::IntegrationTest
  test "a stop of the Tab key in a link or a button is found, with what holds it" do
    found = NestedStops.in(%(<a href="/jobs" class="tile"><small>since <time tabindex="0" data-tip="x">3 minutes ago</time></small></a>))
    assert_equal [ %(<time tabindex="0" data-tip="x"> in <a href="/jobs" class="tile">) ], found
    assert_equal 1, NestedStops.in(%(<button type="button"><span tabindex="0">x</span></button>)).size
    assert_equal 1, NestedStops.in(%(<a href="/a"><button>x</button></a>)).size
    assert_equal 1, NestedStops.in(%(<button><p><a href="/a">x</a></p></button>)).size
    assert_equal 1, NestedStops.in(%(<a href="/a"><input name="q"></a>)).size
  end

  test "what the Tab key passes by may stand in a link, and a stop may stand beside one" do
    assert_empty NestedStops.in(%(<a href="/jobs"><time data-tip="x">3 minutes ago</time><i tabindex="-1"></i><input type="hidden" name="a"></a>))
    assert_empty NestedStops.in(%(<p><a href="/a">a</a> <span tabindex="0" data-tip="x">b</span> <button>c</button></p>))
    assert_empty NestedStops.in(%(<a name="top"><span tabindex="0">an anchor without an address is no link</span></a>))
    assert_empty NestedStops.in(%(<form><button>Go</button><a href="/a">a</a></form>))
  end

  test "every page that a test of a controller asks for is looked at" do
    assert_includes ActionDispatch::IntegrationTest.ancestors, NestedStops
    get preferences_path
    assert_response :success
    assert_empty NestedStops.in(response.body)
  end
end
