# How the page Jobs says things
module JobsHelper
  OUTCOMES = { "done" => "finished", "again" => "to be tried again", "failed" => "failed" }.freeze
  STATES   = { "waiting" => "Waiting", "running" => "Running", "later" => "Later", "failed" => "Failed" }.freeze

  # The page with something of it changed. All of it is in the address.
  #
  # @param board [JobBoard]
  # @return [String]
  def board_path(board, anchor: nil, **changed)
    collection, span, mark = %i[collection span mark].map { board.public_send(it) }
    jobs_path(collection: collection&.slug, span: span.name, mark: mark&.to_s, anchor:, **changed)
  end

  # A mark that is clicked again goes away
  #
  # @return [Hash] attributes of a link to a mark
  def mark_link(board, kind, value)
    mark = "#{kind}:#{value}"
    here = board.mark.to_s == mark
    { href: board_path(board, mark: (mark unless here), anchor: "#{kind}s"), "aria-current": ("true" if here), data: { turbo_action: "replace" } }
  end

  # @param counts [Hash{String => Integer}] of Run.by_time
  # @return [String] such as "3 finished, 1 failed"
  def outcomes(counts) = to_sentence(counts.map { |outcome, count| "#{count} #{OUTCOMES[outcome]}" }).presence || "nothing was run"

  # @param seconds [Float, nil]
  # @return [String, nil] such as "0.24 s", "12 s" or "3 min 20 s"
  def seconds_in_words(seconds)
    return unless seconds

    minutes, rest = seconds.divmod(60)
    return "#{minutes} min #{rest.round} s" if minutes.positive?

    "#{number_with_precision(rest, precision: 2, significant: true, strip_insignificant_zeros: true)} s"
  end

  # What a job was about: its document or source, and how many more
  #
  # @param subjects [Array<JobBoard::Subjects::Subject>]
  def about_job(subjects)
    first, *more = subjects
    return tag.span("–", class: "quiet") unless first

    safe_join([ link_to(first.name, subject_path(first), data: { turbo: first.source.present? }), *(" and #{more.size} more" if more.any?) ])
  end

  # In the graph once it is in the memory, as on the pages of the sources
  def subject_path(subject)
    source, collection, place = subject.to_h.values_at(:source, :collection, :place)
    return collection_source_path(collection, source) if source

    place ? graph_path_of(place, collection) : subject.document.web_address
  end

  # What went wrong with a job may name a path of the server, as an error of the system does
  #
  # @param message [String, nil]
  # @return [String] as it is for an administrator, else without paths and queries, see Source::Place
  def job_message(message) = Current.user&.admin? ? message.to_s : Source::Place.new(nil).hide_in(message)

  # @param row [JobBoard::Behind::Row]
  def job_state(row)
    state, seconds = row.to_h.values_at(:state, :seconds)
    message = job_message(row.message)
    case state
    when "waiting" then "Waiting"
    when "done"    then "Finished in #{seconds_in_words(seconds)}"
    when "again"   then "To be tried again: #{message}"
    else tag.span("Failed: #{message}", class: "bad")
    end
  end

  # @param process [SolidQueue::Process]
  # @param tasks [Integer] how many are on a schedule
  # @return [String] what it does
  def works_on(process, tasks)
    kind, about = process.values_at(:kind, :metadata)
    case kind
    when "Worker"     then "#{about["queues"].to_s.split(",").to_sentence}, #{pluralize(about["pool_size"].to_i, "thread")}"
    when "Dispatcher" then "jobs that wait for a time"
    when "Scheduler"  then pluralize(tasks, "task")
    else "the other processes"
    end
  end
end
