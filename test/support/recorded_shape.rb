# The recordings were made before there were collections (0.4). This turns what
# is asked and answered now into what it was called then, so that they still tell
# whether an answer has changed. Nothing else may be hidden here, and nothing in
# the application may use it. It goes when the recordings are made anew (2.8).
module RecordedShape
  # New address => the old one
  PREFIX = %r{\A/c/[^/]+(?=/(?:api|export)/)}
  # What an address began with that is now a collection's
  SCOPED = %r{\A/(?:api|export)/}
  # New name of a field => the old one. Steps 2.4 and 2.5 add theirs.
  # 2.4: the facets are no fields of their own any more
  FIELDS = { "venue" => "journal", "vocabulary" => "mesh", "headings" => "mesh", "vocabulary_tags" => "mesh_tags" }.freeze
  # What the authors plugin answers now => where it was (step 2.4)
  AUTHORS = [ %r{/api/x/authors/?(?=\?|\z)}, "/api/authors" ].freeze
  # A colour a chart of the crew names now => the value it had (step 2.7)
  COLOURS = { "token:document" => "#338ced", "token:ink-2" => "#a3b1c6",
              "token:c1" => "#338ced", "token:c2" => "#e76624", "token:c3" => "#00a888" }.freeze

  module_function

  # @param path [String] as it was asked then
  # @return [String] as it is asked now
  def address(path, collection) = path.match?(SCOPED) ? "/c/#{collection.slug}#{path.sub(%r{\A/api/authors(?=\?|\z)}, "/api/x/authors")}" : path

  # @param path [String] as it is asked now
  # @return [String]
  def old_address(path) = path.sub(PREFIX, "").sub(*AUTHORS)

  # @param answer [Object] of the server, read from its JSON
  # @return [Object] with the old names
  def old(answer)
    case answer
    when Hash  then fields_of(answer).to_h { |name, value| [ FIELDS.fetch(name, name), old(old_value(name, value)) ] }
    when Array then answer.map { old(it) }
    else COLOURS.fetch(answer, answer)
    end
  end

  # The facets that were fields of an article
  FACETS = %w[pmid doi pmcid journal].freeze

  # An article's facets were fields of its own, and nobody said in how many
  # pieces it is. What is said twice now has to be the same both times, and what
  # was not said then stays, so that it is seen as new.
  #
  # @return [Hash] any other answer as it is
  def fields_of(answer)
    return answer unless answer["kind"] == "article" && answer.key?("facets")

    facets = answer["facets"].to_h { |facet| [ facet["key"], only(facet["values"].map { it["text"] }) ] }
    said   = { "journal" => answer["venue"], "authors" => only(answer["people"]) }
    twice  = said.reject { |key, value| facets[key] == value || (value == [] && !facets.key?(key)) }
    more   = { "twice" => twice, "facets" => facets.except(*FACETS, "authors"), "pieces" => answer["pieces"] }.reject { |key, value| value == (key == "pieces" ? 1 : {}) }
    { **answer.slice("kind", "name", "id"), **FACETS.first(3).to_h { [ it, facets[it] ] }, "url" => answer["url"], "authors" => answer["people"], "journal" => facets["journal"],
      **answer.except("kind", "name", "id", "url", "venue", "people", "facets", "pieces"), **more }
  end

  # @return [Object] the value itself when there is one, all of them otherwise
  def only(values) = values.one? ? values.first : values

  # @return [Object] as it was: a tag was of MeSH or not, and a row stood for
  #   memories. Another vocabulary than MeSH stays, and is seen.
  def old_value(name, value)
    case name
    when "vocabulary" then { "mesh" => true, nil => false }.fetch(value, value)
    when "stands_for" then value.map { it["kind"] == "proposition" || it["kind"] == "article" ? it["id"] : it }
    else value
    end
  end
end
