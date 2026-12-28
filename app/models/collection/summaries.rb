# What a list of collections says of each: how many documents it holds, and how
# many sources of which kinds. Counted for all of them at once.
class Collection::Summaries
  # documents: that are not forgotten, sources: how many, kinds: of them, each once
  Summary = Data.define(:documents, :sources, :kinds) do
    # @return [String] such as "3 · Shelf, Website", a kind whose plugin is gone by its name; "none"
    def sources_in_words
      return "none" if kinds.empty?

      "#{sources} · #{kinds.map { |kind| Htmseek.registry.source(kind)&.about&.title || kind }.join(", ")}"
    end
  end

  # @param collections [Array<Collection>]
  def initialize(collections) = @ids = collections.map(&:id)

  # @param collection [Collection] one of them
  # @return [Summary] kinds: each once, by name
  def of(collection)
    id    = collection.id
    kinds = sources.fetch(id, {})
    Summary.new(documents: documents.fetch(id, 0), sources: kinds.values.sum, kinds: kinds.keys.sort)
  end

  private
    # @return [Hash{Integer => Integer}] number of a collection => its documents that are not forgotten
    def documents
      @documents ||= Document.where(collection_id: @ids).live.group_and_count(:collection_id).to_hash(:collection_id, :count)
    end

    # @return [Hash{Integer => Hash{String => Integer}}] number of a collection => kind => its sources
    def sources
      @sources ||= Source.where(collection_id: @ids).group_and_count(:collection_id, :kind).all
                         .group_by { it[:collection_id] }.transform_values { |rows| rows.to_h { [ it[:kind], it[:count] ] } }
    end
end
