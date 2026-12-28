# The settings, which are the same for all collections: /settings
get    "settings"               => "settings#index", as: :settings
get    "settings/:section"      => "settings#show", as: :settings_section
patch  "settings/:section"      => "settings#update"
delete "settings/:section/:key" => "settings#destroy", as: :setting
