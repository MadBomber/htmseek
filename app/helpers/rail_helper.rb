# The rail on the left: HTMseek's views, then the pages beside them
module RailHelper
  # Name and icon (SVG paths, 24 by 24) of each view of HTMseek
  VIEWS = {
    overview: [ "Overview", [ "M8 3c0 5 3 6 3 9s-3 4-3 9", "M16 3c0 5-3 6-3 9s3 4 3 9" ] ],
    graph: [ "Graph", [ "M6 6m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M18 8m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M10 18m-2.5 0a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", "M8.4 6.6l7.2 1", "M7 8.3l2.2 7.3", "M16.5 10l-4.8 6.200" ] ],
    knowledge: [ "Knowledge", [ "M12 3l4 4-4 4-4-4z", "M5 14l3 3-3 3-3-3z", "M19 14l3 3-3 3-3-3z", "M9.500 9.500l-3 5", "M14.500 9.500l3 5", "M8.500 17h7" ] ],
    observatory: [ "Charts", [ "M4 20V4", "M4 20h16", "M8 16v-4", "M12.500 16V7", "M17 16v-6" ] ],
    search: [ "Search", [ "M10.500 10.500m-6.500 0a6.500 6.500 0 1 0 13 0a6.500 6.500 0 1 0-13 0", "M15.500 15.500L20 20" ] ],
    ask: [ "Ask", [ "M4 5h16v11H11l-5 4v-4H4z", "M8 9.500h8", "M8 12.500h5" ] ],
    memory: [ "Memory", [ "M4 6c0-1.700 3.600-3 8-3s8 1.300 8 3-3.600 3-8 3-8-1.300-8-3z", "M4 6v12c0 1.700 3.600 3 8 3s8-1.300 8-3V6", "M4 12c0 1.700 3.600 3 8 3s8-1.300 8-3" ] ]
  }.freeze

  # The same of the pages that Rails draws
  PLACES = {
    collections: [ "Collections", [ "M4 4h7v7H4z", "M13 4h7v7h-7z", "M4 13h7v7H4z", "M13 13h7v7h-7z" ] ],
    sources: [ "Sources", [ "M5 19m-1.500 0a1.500 1.500 0 1 0 3 0a1.500 1.500 0 1 0-3 0", "M4 11a9 9 0 0 1 9 9", "M4 5a15 15 0 0 1 15 15" ] ],
    settings: [ "Settings", [ "M4 7h9", "M17 7h3", "M15 7m-2 0a2 2 0 1 0 4 0a2 2 0 1 0-4 0", "M4 17h3", "M11 17h9", "M9 17m-2 0a2 2 0 1 0 4 0a2 2 0 1 0-4 0" ] ],
    plugins: [ "Plugins", [ "M9 3v5", "M15 3v5", "M6 8h12v3a6 6 0 0 1-12 0z", "M12 17v4" ] ],
    jobs: [ "Jobs", [ "M12 12m-8 0a8 8 0 1 0 16 0a8 8 0 1 0-16 0", "M12 7.500V12l3 2" ] ],
    session: [ "Sign in", [ "M13 4h6v16h-6", "M4 12h10", "M10 8l4 4-4 4" ] ]
  }.freeze

  # Memory is for who is signed in
  def rail_views = authenticated? ? VIEWS : VIEWS.except(:memory)

  # Only who is signed in can change anything
  #
  # @return [Hash{Symbol => String}] a key of PLACES => its address
  def rail_places
    return { collections: collections_path, session: new_session_path } unless authenticated?

    { collections: collections_path, **(open_collection ? { sources: collection_sources_path(open_collection) } : {}),
      **(Current.user&.admin? ? { settings: settings_path } : {}), plugins: plugins_path, jobs: jobs_path }
  end

  # @param place [Symbol] of PLACES
  # @param address [String]
  # @param here [Symbol, nil] the place of the page that is open
  def rail_place(place, address, here)
    name, paths = PLACES.fetch(place)
    link_to(safe_join([ rail_icon(paths), name ]), address, class: "view", id: "rail-#{place}", "aria-current": { here => "page" }[place])
  end

  def rail_icon(paths)
    tag.svg(safe_join(paths.map { tag.path(d: it) }), viewBox: "0 0 24 24", "aria-hidden": true)
  end
end
