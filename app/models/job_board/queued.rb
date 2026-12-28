# A job as it lies in the queue: what it is and what it is about, read from its arguments. Its class may
# be gone.
class JobBoard::Queued
  # @param job [SolidQueue::Job]
  def initialize(job)
    @job   = job
    @given = job.arguments.to_h["arguments"].to_a
    @class = job.class_name
  end

  def queue = @job.queue_name

  # @param titles [Pipeline::Titles]
  # @return [String]
  def title(titles)
    name = @class == QueuedSteps::RUNNER ? @given.first.to_s : @class # HTM's jobs are all run by one class, which is told their name
    JobBoard::Names.of(name, step, titles)
  end

  # @return [Hash{String => Array<Integer>}] as in Run
  def about
    { QueuedSteps::RUNNER => { "nodes" => QueuedSteps.of(nil, @given.last.then { it.is_a?(Hash) ? it : {} }).last },
      "EnrichJob" => { "documents" => @given[2].to_a }, "ReadSourceJob" => { "readings" => @given[1..1].to_a } }.fetch(@class, {})
  end

  # @return [String, nil]
  def step = { QueuedSteps::RUNNER => QueuedSteps::STEPS[@given.first]&.to_s, "EnrichJob" => "enricher:#{@given[1]}" }[@class]
end
