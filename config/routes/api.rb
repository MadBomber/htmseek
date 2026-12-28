# What the views of a collection ask for: /c/:collection/api/...
#
# A new route needs a recording (test/controllers/api/recordings_test.rb).
get  "results"  => "results#index"
get  "close"    => "results#close"
get  "values"   => "results#values"

get  "names"    => "htmseek#names"
get  "status"   => "htmseek#status"
get  "overview" => "htmseek#overview"
post "reload"   => "htmseek#reload"
get  "graph"    => "graphs#show"

{ articles: "article", propositions: "proposition", entities: "entity", tags: "tag", topics: "topic" }.each do |plural, kind|
  get "#{plural}/:id" => "things#show", kind:
end

# What is stored of an article, and taking it out of the memory and back
scope "documents", controller: :documents do
  get  :forgotten
  get  ":id/history"          => "documents#history"
  get  ":id/versions/:number" => "documents#version"
  post ":id/forget"           => "documents#forget"
  post ":id/restore"          => "documents#restore"
end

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

scope "ask", controller: :questions do
  post "/"       => "questions#create"
  post :follow
  post :stop
  get  :current
  get  :runs
  get    "pages"          => "questions#index"
  get    "pages/:id"      => "questions#show"
  delete "pages/:id"      => "questions#destroy"
  post   "pages/:id/keep" => "questions#keep"
end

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
