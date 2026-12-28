# Writes down that a job was run, when it is over. Whatever goes wrong here stays here: the job was done
# all the same.
class Run::Recorder
  # They leave too many rows that say nothing, so only what fails is written down
  EVERY_MINUTE = %w[TickJob].freeze

  # @param job [ActiveJob::Base]
  # @param seconds [Float] that it took
  # @param raised [Exception, nil] what it ended with
  def initialize(job, seconds, raised = nil)
    @job     = job
    @seconds = seconds
    @raised  = raised
  end

  # @return [Integer, nil] number of the row, if there is one
  def call
    db = Run.db
    db.transaction(savepoint: :only) { Run.dataset.insert(row) } if worth_it?
  rescue StandardError => e
    Rails.logger.warn "The run of #{@job.class} was not written down: #{ErrorReport.new(e).summary}"
    nil
  end

  # @return [String] one of Run::OUTCOMES
  def outcome
    return "again" if @job.tried_again

    trouble ? "failed" : "done"
  end

  # @return [Exception, nil] what went wrong, also when the job itself dealt with it. HTM wraps what is for good.
  def trouble
    error = @raised || @job.trouble
    error.is_a?(HTM::Jobs::PermanentFailure) ? error.cause || error : error
  end

  # @return [Hash]
  def row
    notes = { job: @job.class.name, about: {}, **@job.notes }
    error = trouble
    said  = { error: error.class.name, message: HtmseekRecord.short(ErrorReport.new(error).first_line) } if error
    { **notes, **said.to_h, about: Sequel.pg_jsonb(notes[:about]), outcome:, seconds: @seconds }
  end

  private
    def worth_it? = outcome == "failed" || EVERY_MINUTE.exclude?(@job.class.name)
end
