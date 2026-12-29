# The sources of a collection: /c/:collection/sources
number = /\d{1,18}/

resources :sources, constraints: { id: number, source_id: number } do
  scope module: :sources do
    resources :readings, only: :create
    resource :pause, only: %i[create destroy]
    resource :retry, only: :create
    resource :refusals, only: :destroy
    resource :loss, only: %i[create destroy]
  end
end

resources :enrichers, only: :update, constraints: { id: /[\w-]+/ }
