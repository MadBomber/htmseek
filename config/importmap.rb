# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# The libraries of others, as vendor/npm/build.rb made them of vendor/npm/package.json and its lock file, where the
# versions are (docs/running/libraries.md). None is preloaded: a page's own script imports the name when it needs it,
# and what two of them share (vendor/javascript/chunk-….digested.js) they import by themselves.
pin "3d-force-graph", to: "3d-force-graph.js", preload: false # @1.82.0, with three.js: public/js/graph/picture.js, when a picture is drawn
pin "float-tooltip", to: "float-tooltip.js", preload: false # @1.8.1, the same copy the graph has
pin "vega-embed", to: "vega-embed.js", preload: false # @7.1.0, with Vega 6.2.0 and Vega-Lite 6.4.3: public/js/charts.js, when a chart is drawn
pin "vega-interpreter", to: "vega-interpreter.js", preload: false # @2.1.0, instead of eval, which the content security policy forbids
