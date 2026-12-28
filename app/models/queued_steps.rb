# Which of HTM's steps wait in the queue, or are at work, for which memories. A job
# that failed is none of them.
class QueuedSteps
  RUNNER = "HTM::Jobs::ActiveJobRunner"
  STEPS  = { "GenerateEmbeddingsBatchJob" => :embedding, **HTM::StepFailures::STEPS.invert }.transform_keys { "HTM::Jobs::#{it}" }.freeze

  # @return [Hash{Symbol => Set<Integer>}] step => numbers of memories
  def self.all
    waiting.pluck(:arguments).each_with_object(Hash.new { |all, step| all[step] = Set.new }) do |job, found|
      name, params = job["arguments"]
      found[STEPS[name]].merge(params.values_at("node_id", "node_ids").flatten.compact)
    end
  end

  # @return [ActiveRecord::Relation]
  def self.waiting = SolidQueue::Job.where(class_name: RUNNER, finished_at: nil).where.missing(:failed_execution)
end
