# Ways into the search of a collection
module SearchHelper
  # A document in the graph of itself, open beside it
  #
  # @param id [Integer]
  def graph_path_of(id, collection) = "#{collection_path(collection)}#/search/graph?f=only..#{id}&d=#{id}"

  # A number of documents that leads to them
  #
  # @param count [Integer]
  # @param collection [Collection]
  # @param source [Source, nil] only what comes from it
  # @return [String] plain when there are none
  def documents_link(count, collection, source: nil)
    number = number_with_delimiter(count)
    return number if count.zero?

    query = "?#{{ f: "facet.source.#{source.id}" }.to_query}" if source
    link_to number, "#{collection_path(collection)}#/search/results#{query}", data: { turbo: false }, "aria-label": "Show the #{pluralize(number, "document")} of #{(source || collection).name}"
  end
end
