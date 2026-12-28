# How the list of the collections says things
module CollectionsHelper
  # @param summary [Collection::Summaries::Summary]
  # @return [String] such as "3 · Shelf, Website"; "none"
  def sources_of(summary)
    return "none" if summary.sources.zero?

    "#{summary.sources} · #{summary.kinds.map { kind_title(it) }.join(", ")}"
  end

  # @param kind [String] of a source
  # @return [String] what it is called; the kind itself when its plugin is gone
  def kind_title(kind) = Htmseek.registry.source(kind)&.about&.title || kind

  # @return [String] how the documents of a collection are read
  def read_as(collection)
    collection.reading_domain&.title || "General. The plugin of its domain, #{collection.domain}, is missing"
  end

  def seen_by(collection) = collection.public? ? "Everyone" : "Signed in only"
end
