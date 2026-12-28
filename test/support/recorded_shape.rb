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
    else answer
    end
  end
end
