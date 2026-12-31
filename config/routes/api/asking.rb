# Questions to the crew (step 4.5)
scope "ask", controller: :questions do
  post "/"       => "questions#create"
  post :follow
  post :stop
  get  :current
  get  :runs
  get  :starters, to: "starters#index"
  get    "pages"          => "questions#index"
  get    "pages/:id"      => "questions#show"
  delete "pages/:id"      => "questions#destroy"
  post   "pages/:id/keep" => "questions#keep"
end
