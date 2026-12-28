# A place that a collection is filled from, read on a schedule. What can be read
# there, and how, is for the plugin of its kind.
class Source < HtmseekRecord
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

  # @return [Class] of the plugin; nil when it is not installed
  def plugin = Htmseek.registry.source(kind)

  # @return [Htmseek::Attached]
  def attached = Htmseek::Attached.new(id:, name:, where:, settings:, last_read_at:)

  # @return [Htmseek::Source] what does the reading
  def reader = plugin.new(attached)

  # @return [Hash{String => Object}] the settings of its kind, with its own in their place
  def settings = Htmseek::Settings.section(kind, source: self).merge(overrides.to_h)

  # @return [Integer, nil] how many new documents one reading takes; nil: all
  def limit = plugin.about.limit(settings)

  # @param number [Integer, String] for this source only
  def limit=(number)
    key = plugin&.about&.limit_setting or return
    self.overrides = overrides.to_h.merge(key => Integer(number, exception: false) || number)
  end

  # Starts reading it, unless that is going on already
  #
  # @param trigger [String] "schedule" or "manual"
  # @return [Reading]
  def check(trigger: "schedule")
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

  # The documents stay in the collection. Those that wait and that no other source has are given up.
  def remove
    db.transaction do
      others = Listing.exclude(source_id: id).select(:document_id)
      Document.waiting.where(id: listings_dataset.select(:document_id)).exclude(id: others).delete
      destroy
    end
  end

  def paused?       = paused
  def interval_name = INTERVALS.key(every_hours)
  def last_reading  = readings_dataset.first

  def before_validation
    self.name  = name.to_s.strip
    self.where = where.to_s.strip
    super
  end

  def validate
    super
    validates_presence :name
    validates_max_length LONGEST, :name
    validates_unique(:name, message: "belongs to another source of this collection") { |all| all.where(collection_id:) }
    validates_includes INTERVALS.values, :every_hours, message: "is not one of the choices"
    plugin ? validate_place : errors.add(:kind, "is not installed")
  end

  private
    # @return [Reading]
    def begin_reading(trigger)
      update(next_read_at: every_hours.hours.from_now)
      add_reading(trigger:).tap { |reading| self.class.after_commit { CheckFeedJob.perform_later(collection_id, reading.id) } }
    end

    def validate_place
      plugin.check(where).each { errors.add(:where, it) }
      errors.add(:where, "belongs to a source that is already here") if place_taken?
      validate_overrides
    end

    # @return [Boolean] whether another source of the collection reads the same place
    def place_taken?
      own = plugin.place(where)
      Source.where(collection_id:, kind:).exclude(id: id || 0).select_map(:where).any? { plugin.place(it) == own }
    end

    def validate_overrides
      overrides.to_h.each { |key, value| Htmseek::Settings.setting(kind, key).cast(value) }
    rescue Htmseek::Settings::Invalid => e
      errors.add(:base, e.message.humanize)
    end
end
