# Readings that were given up as their source did not answer, and whose worker still waits
# for it. Ruby cannot interrupt a thread that hangs in a call of the system, as for a file on
# a server that went away. Only a restart of the jobs frees the worker. Until then the source
# is not given another one, or two such sources would keep all others from being read.
module Reading::Hanging
  ADVICE = "An earlier reading still hangs in its worker, as the source does not answer. A restart of the jobs frees it".freeze

  class << self
    # @return [Array<Reading>]
    def all
      ids = Reading::Jobs.at_work
      ids.empty? ? [] : Reading.failed.where(id: ids.to_a).all.select { it.overdue?(it.finished_at) }
    end

    # @param source [Source]
    # @return [Boolean]
    def in?(source) = all.any? { it.source_id == source.id }
  end
end
