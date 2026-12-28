# One document, name or term (step 4.2)
{ articles: "article", propositions: "proposition", entities: "entity", tags: "tag", topics: "topic" }.each do |plural, kind|
  get "#{plural}/:id" => "things#show", kind:
end

# What is called something, for the palette
get "find" => "finds#show"

# What is stored of an article, and taking it out of the memory and back
scope "documents", controller: :documents do
  get  :forgotten
  get  :unfound # of a source
  get  ":id/history"          => "documents#history"
  get  ":id/versions/:number" => "documents#version"
  post ":id/forget"           => "documents#forget"
  post ":id/restore"          => "documents#restore"
end
