# A search must list what it counts. HTM counts by what is written on the memories,
# the list is made of the documents that are there; this is where the two have to agree
module WholeLists
  # @param collection [Collection]
  # @param string [String] a query, without a page
  # @return [Array(Integer, Array<Integer>)] the total, and the documents on all pages
  def total_and_listed(collection, string)
    Htmseek::Memory.forget_recalls # a second change within some seconds is told later, see Collection#changed!
    Htmseek::ResultSet::Asking.reset!
    query = Htmseek::Query.read(string)
    set   = Htmseek::ResultSet.new(query, collection)
    [ set.total, (1..set.pages).flat_map { |page| Htmseek::ResultSet.new(query.on_page(page), collection).hits.map(&:id) } ]
  end

  # @param queries [Array<String>]
  def assert_whole_lists(collection, *queries)
    collection.refresh
    queries.each do |string|
      total, listed = total_and_listed(collection, string)
      assert_equal [ total, [] ], [ listed.size, listed.tally.select { |_, times| times > 1 }.keys ], "#{string.inspect} counts #{total} and lists #{listed}"
    end
  end
end
