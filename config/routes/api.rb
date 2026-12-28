# What the views of a collection ask for: /c/:collection/api/...
#
# A new route needs a recording (test/controllers/api/recordings_test.rb).
# Each part of the search has a file of its own.
%w[results charts drawing asking things].each { draw "api/#{it}" }

get  "names"    => "htmseek#names"
get  "status"   => "htmseek#status"
get  "overview" => "htmseek#overview"
post "reload"   => "htmseek#reload"
get  "graph"    => "graphs#show"

scope "observatory", controller: :observatory do
  get :charts
  get :meaning
  get "facets/:key" => "observatory#facet"
end

scope "knowledge", controller: :knowledge do
  %i[meta relations leads ego edge matrix].each { get it }
  get "graph" => "knowledge#graph_view"
end

get  "search/choices" => "searches#choices"
post "search"         => "searches#create"

scope "memory", controller: :memory do
  %i[caretakers proposals health closeness life].each { get it }
  post :look
  post :ask
  get  "cases/:team"             => "memory#cases"
  %i[apply dismiss undo].each  { |change| post "proposals/:id/#{change}" => "memory##{change}" }
  get "notes"                  => "notes#index"
  %i[forget restore].each      { |change| post "notes/:id/#{change}" => "notes##{change}" }
end

# What the plugins answer: /c/:collection/api/x/<plugin>/... Their controllers are Htmseek::PluginControllers.
Htmseek.registry.plugins.each do |plugin|
  plugin.engines.each { |engine| mount engine => "x/#{plugin.name}" }
end

match "*path" => "missing#show", via: :all
