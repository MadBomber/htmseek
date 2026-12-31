# What is being done in the background, for all collections: /jobs?collection=sleep&span=7d&mark=step:tags
get "jobs" => "jobs#index", as: :jobs
namespace :jobs do
  resource  :list,      only: :show               # ?state=waiting|running|later|failed&queue=&page=
  resource  :hold,      only: %i[create destroy]  # all work of the models waits until somebody lets it go on
  resources :retries,   only: :create             # does again what failed: collection=, and step=, error=, document= or answers=1
  resources :leftovers, only: %i[update destroy]  # a failed job that is no step of a document: again, or discarded
end
