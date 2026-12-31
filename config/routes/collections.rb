# The collections one can open, making one, and changing its name and who sees it.
# The change is not named by resources: "collection" is the page of one, /c/:collection.
resources :collections, only: %i[index new create edit], param: :slug
patch "collections/:slug" => "collections#update", as: :change_collection
