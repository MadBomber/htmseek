# A place that a collection is filled from, read on a schedule. What can be read
# there, and how, is for the plugin of its kind.
class Source < HtmseekRecord
  include Configured
  include Checked

  INTERVALS = { "every 6 hours" => 6, "every 12 hours" => 12, "every day" => 24, "every 3 days" => 72, "every week" => 168 }.freeze
  LONGEST   = 80 # characters of a name

  many_to_one :collection
  one_to_many :readings, order: Sequel.desc(:id)
  one_to_many :listings
  many_to_many :documents, join_table: :htmseek_listings

  dataset_module do
    def by_name = order(Sequel.function(:lower, :name))
    def active  = where(paused: false)
    def due(now = Time.current) = active.where { next_read_at <= now }
  end

  # Starts reading it, unless that is going on already or its plugin is gone
  #
  # @param trigger [String] "schedule" or "manual"
  # @return [Reading, nil]
  def check(trigger: "schedule")
    return unless installed?

    db.transaction do
      lock!
      readings_dataset.going_on.first || begin_reading(trigger)
    end
  end

  def pause = update(paused: true)

  # One that was paused past its time is read soon
  def resume
    update(paused: false)
    ImportNextArticleJob.perform_later
  end

  # The documents stay in the collection, but for its own. Those that wait for
  # their first time in the memory, and that no other source has, are given up.
  def remove
    db.transaction do
      Htmseek::Memory::Store.new(collection).discard(own_documents.or(id: given_up.select(:id)))
      destroy
    end
  end

  # Those whose keys mean something in this source only (key_scope: :source).
  # Without it nobody could tell which they are, so they go with it.
  #
  # @return [Sequel::Dataset]
  def own_documents = Document.where(scope_source_id: id)

  # @return [Time, Symbol] :paused or :no_plugin when it is not read again
  def next_reading
    return :no_plugin unless installed?

    paused ? :paused : next_read_at
  end

  def paused?       = paused
  def interval_name = INTERVALS.key(every_hours)
  def last_reading  = readings_dataset.first

  private
    # @return [Reading]
    def begin_reading(trigger)
      update(next_read_at: every_hours.hours.from_now)
      add_reading(trigger:).tap { |reading| self.class.after_commit { send_for(reading) } }
    end

    # The queue is another database, which may not take the job. Then the reading
    # is over, or the source could not be read any more.
    def send_for(reading)
      CheckFeedJob.perform_later(collection_id, reading.id) or raise ActiveJob::EnqueueError, "the queue did not take the job"
    rescue StandardError => e
      report = ErrorReport.new(e)
      Rails.logger.error "Source #{id} is not read: #{report.summary}"
      reading.fail_with("It could not be begun: #{report.first_line}")
    end

    # @return [Sequel::Dataset]
    def given_up
      others = Listing.exclude(source_id: id).select(:document_id)
      Document.waiting.where(id: listings_dataset.select(:document_id)).exclude(id: others).exclude(id: Version.where(current: true).select(:document_id))
    end
end
