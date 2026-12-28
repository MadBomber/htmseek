# The parts have files of their own in config/routes.
Rails.application.routes.draw do
  root "collections#home"
  get "feeds(/*rest)" => "collections#feeds", format: false # where the sources were before there were collections
  get "vendor/:file" => "htmseek#vendor", constraints: { file: /[\w.-]+/ }, format: false

  # The same for all collections
  resource :session, only: %i[new create destroy]
  resources :collections, only: %i[index new create]
  get "plugins"    => "plugins#index", as: :plugins
  get "jobs"       => "jobs#index", as: :jobs
  get "themes.css" => "themes#show", format: false
  draw :settings

  # The page of a collection. Its views are behind the #: /c/sleep#/graph
  get "c/:collection" => "htmseek#show", as: :collection
  scope "c/:collection", as: :collection do
    get "export/graph.html" => "api/graphs#export", format: false
    draw :sources
    namespace(:api, format: false) { draw :api }
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
