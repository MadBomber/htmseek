# What the steps are called on the pages. A step of a plugin that is gone is called by its name.
class Pipeline::Titles
  # @param collection [Collection, nil] nil: the steps of all of them
  def initialize(collection = nil) = @collection = collection

  # @param step [String] as in Pipeline::Tally
  # @return [String]
  def [](step) = all.fetch(step) { step.delete_prefix("enricher:").humanize }

  def values_at(*steps) = steps.map { self[it] }

  private
    def all = @all ||= { **Pipeline::Levels::TITLES.transform_keys(&:to_s), **enrichers.to_h { [ "enricher:#{it.name}", it.title ] } }

    # @return [Array<Htmseek::EnricherInfo>]
    def enrichers = (@collection ? Htmseek::Enriching.all(@collection) : Htmseek.registry.enrichers).map(&:about)
end
