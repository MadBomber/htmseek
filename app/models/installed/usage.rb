# Where what is installed is used: the sources of each kind, and the collections
# of each domain. One grouped query each.
class Installed::Usage
  # times: how often, collections: in how many, names: of the sources or collections that use it
  Use = Data.define(:times, :collections, :names)

  NONE = Use.new(times: 0, collections: 0, names: [])

  # @param sources [Hash{String => Use}, nil] nil: as the database has them, and domains the same
  def initialize(sources: nil, domains: nil)
    @sources = sources
    @domains = domains
  end

  # @return [Hash{String => Use}] kind of source => its use
  def sources = @sources ||= grouped(Source.dataset, :kind, :collection_id)

  # @return [Hash{String => Use}] domain => its use
  def domains = @domains ||= grouped(Collection.dataset, :domain, :id)

  # @param kind [String] of a source
  # @return [String] such as "attached 3 times in 1 collection"
  def attached(kind)
    use = sources.fetch(kind, NONE)
    times = use.times
    times.zero? ? "not attached yet" : "attached #{counted(times, "time")} in #{counted(use.collections, "collection")}"
  end

  # @param domain [String]
  # @return [String] such as "picked by 2 collections"
  def picked(domain)
    times = domains.fetch(domain, NONE).times
    times.zero? ? "not picked yet" : "picked by #{counted(times, "collection")}"
  end

  private
    def counted(number, noun) = "#{number} #{noun.pluralize(number)}"

    def grouped(rows, key, collection)
      counted = rows.group(key).select(key, Sequel.function(:count).*.as(:times), Sequel.function(:count, collection).distinct.as(:collections),
                                       Sequel.function(:string_agg, :name, "\n").as(:names))
      counted.naked.all.to_h { [ it[key], Use.new(times: it[:times], collections: it[:collections], names: it[:names].split("\n").sort) ] }
    end
end
