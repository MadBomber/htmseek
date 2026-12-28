# What is done on a schedule (config/recurring.yml), and when it was done last
class JobBoard::Tasks
  # key: as in the file, at: when, in words, last: and next: times
  Task  = Data.define(:key, :name, :at, :last, :next)
  SINCE = 8.days # nothing is on a schedule that is longer
  NAMES = { "clear_finished_jobs" => "Clear finished jobs" }.freeze # those without a class

  # @return [Array<Task>] in the order of their names
  def all
    SolidQueue::RecurringTask.order(:key).map do |task|
      key, job, at = task.values_at(:key, :class_name, :schedule)
      Task.new(key:, name: NAMES.fetch(key) { JobBoard::Names::JOBS.fetch(job, key) }, at:, last: [ begun[key], ran[job] ].compact.max, next: task.next_time)
    end
  end

  private
    # @return [Hash{String => Time}] key => when it was last put into the queue
    def begun = @begun ||= SolidQueue::RecurringExecution.group(:task_key).maximum(:run_at)

    # The queue forgets a task with its job, after a day. The last run of each is looked up in the index.
    #
    # @return [Hash{String => Time}] class of a job => when it last came to its end; nil: not for long
    def ran
      @ran ||= begin
        db   = Run.db
        jobs = db.values(JobBoard::Names::JOBS.keys.map { [ it ] }).as(:jobs, [ :name ])
        last = Run.dataset.naked.between(SINCE.ago..).where(job: Sequel[:jobs][:name]).select { max(:finished_at) }
        db.from(jobs).select_hash(:name, last.as(:at))
      end
    end
end
