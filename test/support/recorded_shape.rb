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

  # An article's facets were fields of its own, and nobody said in how many pieces it is
  #
  # @return [Hash] any other answer as it is
  def fields_of(answer)
    return answer unless answer["kind"] == "article" && answer.key?("facets")

    facets = answer["facets"].to_h { |facet| [ facet["key"], facet["values"].first["text"] ] }
    { **answer.slice("kind", "name", "id"), "pmid" => facets["pmid"], "doi" => facets["doi"], "pmcid" => facets["pmcid"], "url" => answer["url"],
      "authors" => answer["people"], "journal" => facets["journal"], **answer.except("kind", "name", "id", "url", "venue", "people", "facets", "pieces") }
  end

  # @return [Object] as it was: a tag was of MeSH or not, and a row stood for memories
  def old_value(name, value)
    case name
    when "vocabulary" then !value.nil?
    when "stands_for" then value.map { it["id"] }
    else value
    end
  end
end
