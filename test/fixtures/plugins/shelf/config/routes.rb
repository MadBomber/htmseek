Htmseek::Shelf::Engine.routes.draw do
  get "items"  => "items#index"
  post "items" => "items#create"
end
