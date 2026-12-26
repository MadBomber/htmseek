# The rail on the left: the Atlas's views, then the feeds
module RailHelper
  # Name and icon (SVG paths, 24 by 24) of each view of the Atlas
  VIEWS = {
    overview: [ "Overview", [ "M8 3c0 5 3 6 3 9s-3 4-3 9", "M16 3c0 5-3 6-3 9s3 4 3 9" ] ],
    graph: [ "Graph", [ "M6 6m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M18 8m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M10 18m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M8.4 6.6l7.2 1", "M7 8.3l2.2 7.3", "M16.5 10l-4.8 6.200" ] ],
    knowledge: [ "Knowledge", [ "M12 3l4 4-4 4-4-4z", "M5 14l3 3-3 3-3-3z", "M19 14l3 3-3 3-3-3z", "M9.500 9.500l-3 5", "M14.500 9.500l3 5", "M8.500 17h7" ] ],
    observatory: [ "Charts", [ "M4 20V4", "M4 20h16", "M8 16v-4", "M12.500 16V7", "M17 16v-6" ] ],
    search: [ "Search", [ "M10.500 10.500m-6.500 0a6.500 6.500 0 1 0 13 0a6.500 6.500 0 1 0-13 0", "M15.500 15.500L20 20" ] ],
    ask: [ "Ask", [ "M4 5h16v11H11l-5 4v-4H4z", "M8 9.500h8", "M8 12.500h5" ] ],
    memory: [ "Memory", [ "M4 6c0-1.700 3.600-3 8-3s8 1.300 8 3-3.600 3-8 3-8-1.300-8-3z", "M4 6v12c0 1.700 3.600 3 8 3s8-1.300 8-3V6", "M4 12c0 1.700 3.600 3 8 3s8-1.300 8-3" ] ]
  }.freeze

  FEEDS_ICON = [ "M5 19m-1.500 0a1.500 1.500 0 1 0 3 0a1.500 1.500 0 1 0-3 0", "M4 11a9 9 0 0 1 9 9", "M4 5a15 15 0 0 1 15 15" ].freeze
  DOOR_ICON  = [ "M13 4h6v16h-6", "M4 12h10", "M10 8l4 4-4 4" ].freeze

  # Memory is for who is signed in
  def rail_views = authenticated? ? VIEWS : VIEWS.except(:memory)

  def rail_icon(paths)
    tag.svg(safe_join(paths.map { tag.path(d: it) }), viewBox: "0 0 24 24", "aria-hidden": true)
  end
end
