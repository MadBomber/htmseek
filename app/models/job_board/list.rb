# The jobs of the queue in one state, a page at a time. Of all collections.
class JobBoard::List
  STATES = %w[waiting running later failed].freeze

  # at: since when it waits, runs or failed, or when it is done; failure: number to do something with it, message: why it failed
  Row = Struct.new(:what, :about, :queue, :at, :failure, :message, keyword_init: true)

  attr_reader :state, :queue, :page

  # @param state [String, nil] one of STATES; failed: only what is no step of a document, see LeftoverJobs
  # @param queue [String, nil]
  # @param page [Integer, String, nil] from 1
  def initialize(state:, queue: nil, page: nil, size: Htmseek::Settings.get("core", "job_rows_shown"))
    @state = STATES.include?(state) ? state : STATES.first
    @queue = queue.presence
    @page  = page.to_i.clamp(1, 1_000_000)
    @size  = size
  end

  def total = @total ||= executions.count

  # @return [Boolean]
  def more? = total > page * @size

  # @return [Array<Row>]
  def rows
    found    = executions.includes(:job).offset((page - 1) * @size).limit(@size).to_a
    queued   = found.index_with { JobBoard::Queued.new(it.job) }
    subjects = JobBoard::Subjects.new(queued.values.map(&:about))
    queued.map do |execution, job|
      Row.new(what: job.title(titles), about: subjects.of(job.about), queue: job.queue, **said(execution))
    end
  end

  private
    def titles = @titles ||= Pipeline::Titles.new

    def executions
      all = { "waiting" => -> { SolidQueue::ReadyExecution.order(:priority, :job_id) }, "running" => -> { SolidQueue::ClaimedExecution.order(:created_at, :id) },
              "later" => -> { SolidQueue::ScheduledExecution.order(:scheduled_at, :id) }, "failed" => -> { LeftoverJobs.all } }.fetch(state).call
      queue ? all.joins(:job).where(solid_queue_jobs: { queue_name: queue }) : all
    end

    # @return [Hash]
    def said(execution)
      since = execution.created_at
      return { at: state == "later" ? execution.scheduled_at : since } unless state == "failed"

      id, why, message = %i[id exception_class message].map { execution.public_send(it) }
      { at: since, failure: id, message: HtmseekRecord.short("#{why}: #{message}") }
    end
end
