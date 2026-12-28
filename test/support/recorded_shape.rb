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
  FIELDS = {}.freeze
  # A colour a chart of the crew names now => the value it had (step 2.7)
  COLOURS = { "token:document" => "#338ced", "token:ink-2" => "#a3b1c6",
              "token:c1" => "#338ced", "token:c2" => "#e76624", "token:c3" => "#00a888" }.freeze

  module_function

  # @param path [String] as it was asked then
  # @return [String] as it is asked now
  def address(path, collection) = path.match?(SCOPED) ? "/c/#{collection.slug}#{path}" : path

  # @param path [String] as it is asked now
  # @return [String]
  def old_address(path) = path.sub(PREFIX, "")

  # @param answer [Object] of the server, read from its JSON
  # @return [Object] with the old names
  def old(answer)
    case answer
    when Hash  then answer.to_h { |name, value| [ FIELDS.fetch(name, name), old(value) ] }
    when Array then answer.map { old(it) }
    else COLOURS.fetch(answer, answer)
    end
  end
end
