# Entries of a listing that say what cannot be. Their documents are left as they are,
# as those that the source is in doubt of, and count as failed.
class Reading::OddEntries
  # @return [Htmseek::Listing] with a doubt in each of them
  attr_reader :listing

  # @return [Hash{String => String}] key => what is wrong, in words
  attr_reader :problems

  # @param listing [Htmseek::Listing]
  def initialize(listing)
    entries   = listing.entries
    @problems = { **contradictions(entries), **entries.to_h { [ it.key, it.problems.first ] }.compact }
    @listing  = @problems.empty? ? listing : listing.with(entries: entries.map { |entry| in_doubt(entry, @problems[entry.key]) })
  end

  private
    # @return [Hash{String => String}] keys that are listed as there and as gone
    def contradictions(entries)
      gone, there = entries.partition(&:gone).map { |some| some.map(&:key) }
      (gone & there).index_with { "The entry #{it.inspect} is listed twice, as there and gone" }
    end

    # @param problem [String, nil]
    # @return [Htmseek::Entry]
    def in_doubt(entry, problem) = problem ? entry.with(gone: false, note: nil, doubt: problem) : entry
end
