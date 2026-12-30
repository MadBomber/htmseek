# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# The libraries of others, as vendor/npm/build.rb made them of vendor/npm/package.json and its lock file, where the
# versions are (docs/running/libraries.md). None is preloaded: a page's own script imports the name when it needs it,
# and what two of them share (vendor/javascript/chunk-….digested.js) they import by themselves.
# The version after the @ stands alone at the end of its line: bin/importmap audit and outdated read it to the next blank.

# With three.js: public/js/graph/picture.js imports it when a picture is drawn
pin "3d-force-graph", to: "3d-force-graph.js", preload: false # @1.82.0
# The same copy the graph has: public/js/tips/following.js imports it when the first tooltip follows the pointer
pin "float-tooltip", to: "float-tooltip.js", preload: false # @1.8.1
# With Vega 6.2.0 and Vega-Lite 6.4.3: public/js/charts.js imports it when a chart is drawn
pin "vega-embed", to: "vega-embed.js", preload: false # @7.1.0
# Instead of eval, which the content security policy forbids
pin "vega-interpreter", to: "vega-interpreter.js", preload: false # @2.1.0
