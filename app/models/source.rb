# A place that a collection is filled from, read on a schedule. What can be read
# there, and how, is for the plugin of its kind.
class Source < HtmseekRecord
  include Configured
  include Checked
  include Contents
  include Timed
  include Looking
  include Beginning
  include Failing
  include Questions

  LONGEST = 80 # characters of a name

  many_to_one :collection
  one_to_many :readings, order: Sequel.desc(:id)
  one_to_many :listings
  one_to_many :refusals
  many_to_many :documents, join_table: :htmseek_listings

  dataset_module do
    def by_name = order(Sequel.function(:lower, :name))
    def active  = where(paused: false)
    def due(now = Time.current) = active.where { next_read_at <= now }
  end

  # @return [Integer, Rational, nil] every_minutes, in hours
  def every_hours = every_minutes.is_a?(Integer) ? (every_minutes / 60r).then { it.denominator == 1 ? it.to_i : it } : every_minutes

  # @param hours [Numeric, String] what is no number is left for the validation to refuse
  def every_hours=(hours)
    number = Rational(hours.to_s, exception: false)
    self.every_minutes = number ? (number * 60).ceil : hours
  end

  def pause = update(paused: true)

  # One that was paused past its time is read soon
  def resume
    update(paused: false)
    ImportNextDocumentJob.perform_later
  end

  # The documents stay in the collection, but for its own. Those that wait for
  # their first time in the memory, and that no other source has, are given up.
  def remove
    store = Htmseek::Memory::Store.new(collection)
    db.transaction do
      ids = listings_dataset.select_map(:document_id)
      store.discard(own_documents.or(id: given_up.select(:id)))
      destroy
      store.annotate(ids) # they have one source less
    end
  end

  # @return [Time, Symbol] :paused or :no_plugin when it is not read again
  def next_reading
    return :no_plugin unless installed?

    paused ? :paused : next_read_at
  end

  def paused?       = paused

  # @return [String] what it signs with where a person would with their email
  def signature = "source:#{id}"
  def last_reading  = readings_dataset.first
end
