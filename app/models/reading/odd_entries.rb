# Entries of a listing that say what cannot be. Their documents are left as they are,
# as those that the source is in doubt of, and count as failed.
class Reading::OddEntries
  # @return [Htmseek::Listing] with a doubt in each of them
  attr_reader :listing

  # @return [Hash{String => String}] key => what is wrong, in words
  attr_reader :problems

  # @param listing [Htmseek::Listing]
  def initialize(listing)
    @problems = listing.entries.to_h { [ it.key, it.problems.first ] }.compact
    @listing  = @problems.empty? ? listing : listing.with(entries: listing.entries.map { mended(it) })
  end

  private
    def mended(entry) = @problems.key?(entry.key) ? entry.with(gone: false, note: nil, doubt: @problems[entry.key]) : entry
end
