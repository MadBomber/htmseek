# Where what is installed is used: the sources of each kind, and the collections
# of each domain. One grouped query each.
class Installed::Usage
  # times: how often, collections: in how many, names: of the sources or collections that use it
  Use = Data.define(:times, :collections, :names)

  NONE = Use.new(times: 0, collections: 0, names: [])

  # @return [Hash{String => Use}] kind of source => its use
  def sources = @sources ||= grouped(Source.dataset, :kind, :collection_id)

  # @return [Hash{String => Use}] domain => its use
  def domains = @domains ||= grouped(Collection.dataset, :domain, :id)

  private
    def grouped(rows, key, collection)
      counted = rows.group(key).select(key, Sequel.function(:count).*.as(:times), Sequel.function(:count, collection).distinct.as(:collections),
                                       Sequel.function(:string_agg, :name, "\n").as(:names))
      counted.naked.all.to_h { [ it[key], Use.new(times: it[:times], collections: it[:collections], names: it[:names].split("\n").sort) ] }
    end
end
