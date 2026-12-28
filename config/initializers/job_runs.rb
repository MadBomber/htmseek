# What is run in the background is written down, for the page Jobs (Run::Recorder)
ActiveSupport.on_load(:active_job) do
  # What went wrong, when the job deals with it itself or is tried again later
  attr_accessor :trouble, :tried_again

  # @return [Hash] of the columns of Run, what the job says of itself: step:, about:, collection_id: or job:
  def notes = {}
end

# Comes before the end of the run, which then knows nothing of the error any more. The queue may not have taken it.
ActiveSupport::Notifications.subscribe("enqueue_retry.active_job") do |event|
  job, error = event.payload.values_at(:job, :error)
  job.trouble     = error
  job.tried_again = job.successfully_enqueued?
end

ActiveSupport::Notifications.subscribe("perform.active_job") do |event|
  job, raised = event.payload.values_at(:job, :exception_object)
  Run::Recorder.new(job, event.duration / 1000, raised).call
end
