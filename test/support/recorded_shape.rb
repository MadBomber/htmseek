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
  FIELDS = { "venue" => "journal", "vocabulary" => "mesh", "headings" => "mesh", "vocabulary_tags" => "mesh_tags", "filed" => "mesh" }.freeze
  # What the authors plugin answers now => where it was (step 2.4)
  AUTHORS = [ %r{/api/x/authors/?(?=\?|\z)}, "/api/authors" ].freeze
  # A colour a chart of the crew names now => the value it had (step 2.7)
  COLOURS = { "token:document" => "#338ced", "token:ink-2" => "#a3b1c6",
              "token:c1" => "#338ced", "token:c2" => "#e76624", "token:c3" => "#00a888",
              "token:c4" => "#d28e05", "token:c5" => "#e24d8b", "token:c6" => "#0aac23", "token:c7" => "#9887ef", "token:c8" => "#eb6263" }.freeze

  # What the core said of genes and MeSH in every collection, and says of names
  # and vocabularies now (step 2.5)
  SENTENCES = { "Terms of vocabularies" => "MeSH terms", "Lists of official names" => "Lists of genes, diseases and more" }.freeze
  # Only a part of a sentence with numbers in it
  PHRASE = [ "two names for one thing are never taken for two things", "two names for one gene are never taken for two genes" ].freeze
  # What the page had in a list of its own (step 2.5)
  NEW_FIELDS = %w[tried readable].freeze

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
    else COLOURS.fetch(answer) { SENTENCES.fetch(answer, answer) }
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
    return evidence_of(answer) if answer.key?("status") && answer.key?("venue") && !answer.key?("facets")
    return lead_of(answer) if answer.keys.sort == %w[a c strength via]
    return answer.except(*NEW_FIELDS, *("label" if answer.key?("signatures"))) unless answer["kind"] == "article" && answer.key?("facets")

    facets = answer["facets"].to_h { |facet| [ facet["key"], only(facet["values"].map { it["text"] }) ] }
    said   = { "journal" => answer["venue"], "authors" => only(answer["people"]) }
    twice  = said.reject { |key, value| facets[key] == value || (value == [] && !facets.key?(key)) }
    more   = { "twice" => twice, "facets" => facets.except(*FACETS, "authors"), "pieces" => answer["pieces"] }.reject { |key, value| value == (key == "pieces" ? 1 : {}) }
    { **answer.slice("kind", "name", "id"), **FACETS.first(3).to_h { [ it, facets[it] ] }, "url" => answer["url"], "authors" => answer["people"], "journal" => facets["journal"],
      **answer.except("kind", "name", "id", "url", "venue", "people", "facets", "pieces"), **more }
  end

  # The evidence of these leads A - B - C was on the wrong side: ab had the
  # articles that C shares with B. That was a defect (step 2.5), in three of the
  # four that are recorded.
  WRONG_SIDE = [ [ 148, 810 ], [ 148, 913 ], [ 148, 930 ] ].freeze

  # @return [Hash]
  def lead_of(answer)
    return answer unless WRONG_SIDE.include?([ answer["a"]["id"], answer["c"]["id"] ])

    { **answer, "via" => answer["via"].map { { **it, "ab" => it["bc"], "bc" => it["ab"] } } }
  end

  # What an answer rests on had the number of PubMed, and has the address (step 2.5)
  #
  # @return [Hash]
  def evidence_of(answer)
    url = answer["url"]
    known = { **answer, "url" => url && url[%r{\Ahttps://pubmed\.ncbi\.nlm\.nih\.gov/(\d+)/\z}, 1] || url }
    known.transform_keys { it == "url" ? "pmid" : it }
  end

  # @return [Object] the value itself when there is one, all of them otherwise
  def only(values) = values.one? ? values.first : values

  # @return [Object] as it was: a tag was of MeSH or not, and a row stood for
  #   memories. Another vocabulary than MeSH stays, and is seen.
  def old_value(name, value)
    case name
    when "id", "kind" then value == "filed" ? "mesh" : value
    when "meaning"    then value.to_s.sub(*PHRASE)
    when "vocabulary" then { "mesh" => true, nil => false }.fetch(value, value)
    when "stands_for" then value.map { it["kind"] == "proposition" || it["kind"] == "article" ? it["id"] : it }
    else value
    end
  end
end
