# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# The Graph tab of a search draws with it (public/js/graph/picture.js asks for it when a picture is drawn, so it is not
# preloaded). One file with three.js and all else it needs in it, made by vendor/graph/build.rb, where the versions are.
pin "3d-force-graph", to: "3d-force-graph.js", preload: false # @1.82.0
