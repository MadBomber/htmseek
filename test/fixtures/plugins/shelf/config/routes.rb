Htmseek::Shelf::Engine.routes.draw do
  get "items"  => "items#index"
  post "items" => "items#create"
  get "rooms"  => "rooms#index"
  get "rooms/:action", controller: "rooms", constraints: { action: /direct|known|whose/ }
end
