# What is said of a collection, for people
module Collection::Words
  # @return [String] how its documents are read
  def read_as = reading_domain&.title || "General. The plugin of its domain, #{domain}, is missing"

  # @return [String] who can read it
  def seen_by = public? ? "Everyone" : "Signed in only"
end
