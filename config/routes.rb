Rails.application.routes.draw do
  root "htmseek#show"
  get "vendor/:file" => "htmseek#vendor", constraints: { file: /[\w.-]+/ }, format: false
  get "export/graph.html" => "api/graphs#export", format: false

  resource :session, only: %i[new create destroy]

  resources :feeds do
    scope module: :feeds do
      resources :runs, only: :create
      resource :pause, only: %i[create destroy]
      resource :retry, only: :create
    end
  end

  namespace :api, format: false do
    get  "names"    => "htmseek#names"
    get  "status"   => "htmseek#status"
    get  "overview" => "htmseek#overview"
    post "reload"   => "htmseek#reload"
    get  "graph"    => "graphs#show"

    { articles: "article", propositions: "proposition", entities: "entity", tags: "tag", topics: "topic" }.each do |plural, kind|
      get "#{plural}/:id" => "things#show", kind:
    end

    scope "observatory", controller: :observatory do
      get :charts
      get :meaning
    end

    scope "knowledge", controller: :knowledge do
      %i[meta relations leads ego edge matrix].each { get it }
      get "graph" => "knowledge#graph_view"
    end

    get  "authors"        => "authors#index"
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

    match "*path" => "missing#show", via: :all
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
