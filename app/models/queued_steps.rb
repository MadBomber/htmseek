# Which of HTM's steps wait in the queue, or are at work, for which memories. A job
# that failed is none of them.
class QueuedSteps
  RUNNER = "HTM::Jobs::ActiveJobRunner"
  STEPS  = { "GenerateEmbeddingsBatchJob" => :embedding, **HTM::StepFailures::STEPS.invert }.transform_keys { "HTM::Jobs::#{it}" }.freeze

  # @return [Hash{Symbol => Set<Integer>}] step => numbers of memories
  def self.all
    waiting.pluck(:arguments).each_with_object(Hash.new { |all, step| all[step] = Set.new }) do |job, found|
      step, node_ids = of(*job["arguments"])
      found[step].merge(node_ids)
    end
  end

  # @param job [SolidQueue::Job] of RUNNER
  # @return [Array(Symbol, Array<Integer>)] see .of
  def self.read(job) = of(*job.arguments["arguments"])

  # @param name [String] of one of HTM's jobs
  # @param params [Hash] that it is run with
  # @return [Array(Symbol, Array<Integer>)] its step, nil for a job that is none, and the memories it is for
  def self.of(name, params) = [ STEPS[name], params.values_at("node_id", "node_ids").flatten.compact ]

  # @return [ActiveRecord::Relation]
  def self.waiting = SolidQueue::Job.where(class_name: RUNNER, finished_at: nil).where.missing(:failed_execution)
end
