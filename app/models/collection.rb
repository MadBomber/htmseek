# Documents that are read, searched and drawn together, in a namespace of HTM
# that no other collection sees
class Collection < HtmseekRecord
  include Placed
  include Words

  LONGEST    = 80 # characters of a name
  TELL_EVERY = 5 # seconds at least between two revisions

  one_to_many :sources, order: :name
  one_to_many :documents

  dataset_module do
    def by_name = order(Sequel.function(:lower, :name))

    # @param person [User, nil] nil: a visitor
    def open_to(person) = person ? self : where(public: true)
  end

  class << self
    # @param namespace [String, nil] of its documents, or of what the robots keep about it
    # @return [Collection, nil]
    def holding(namespace) = first(Sequel.|({ namespace: }, { answers_namespace: namespace }))

    # @param name [String]
    # @param domain [String] of the registry
    # @param public [Boolean] whether visitors may read it; not unless it says so
    # @return [Collection]
    # @raise [Sequel::ValidationFailed]
    def start(name:, domain:, **) = create(name:, domain:, **)

    # @param slug [String]
    # @param person [User, nil]
    # @return [Collection, nil] nil also for one that is private, to a visitor
    def visible(slug, person) = open_to(person).first(slug:)
  end

  # Says that its memory is another now: whoever keeps what they read of it reads again. As that is all of it,
  # the revision is raised every few seconds only; what comes in between is told to whoever asks later.
  #
  # @return [void]
  def changed!
    now  = Time.current
    late = Sequel.expr(told_at: (now - TELL_EVERY)..now) # not when told_at is ahead, as after the clock was set
    late = Sequel.function(:coalesce, late, false)
    row  = this.returning(:revision, :told_at, :untold).update(revision: Sequel.case({ late => :revision }, Sequel[:revision] + 1),
                                                               told_at: Sequel.case({ late => :told_at }, now), untold: late)
    values.merge!(row.first)
  end

  # The same, told at once: for the change that somebody made and looks at, as one who forgets a document
  #
  # @return [void]
  def changed_now!
    row = this.returning(:revision, :told_at, :untold).update(revision: Sequel[:revision] + 1, told_at: Time.current, untold: false)
    values.merge!(row.first)
  end

  # @return [Integer] a number that is another when the memory is
  def revision = untold && !(0..TELL_EVERY).cover?(Time.current - told_at) ? tell : super

  # @return [Array<String>] the kinds of its sources
  def kinds = sources_dataset.distinct.order(:kind).select_map(:kind)

  # @return [Hash] as the registry asks about it: domain: and kinds:
  def ground = { domain:, kinds: }

  # @return [Htmseek::Domain, nil] nil when its plugin is gone
  def reading_domain = Htmseek.registry.domain(domain)

  def public?  = public
  def to_param = slug

  def before_validation
    self.name = name.to_s.strip
    settle if new?
    super
  end

  def validate
    super
    validates_presence :name
    validates_max_length LONGEST, :name
    validates_unique :name, where: ->(all, one, _) { all.where(Sequel.function(:lower, :name) => one.name.downcase) }
    # a form that sends nothing for it would store nothing; one that was never given is private
    errors.add(:base, "Say who sees it") if values.key?(:public) && public.nil?
    # one whose plugin has gone since can still be renamed
    errors.add(:domain, "is not installed") if (new? || column_changed?(:domain)) && !reading_domain
  end

  private
    # Raises the revision for what was not told yet. Nobody waits here for somebody who writes: then that is told next time.
    #
    # @return [Integer]
    def tell
      free = this.where(untold: true).for_update.skip_locked.select(:id)
      row  = self.class.dataset.where(id: free).returning(:revision, :told_at, :untold)
                 .update(revision: Sequel[:revision] + 1, told_at: Time.current, untold: false).first
      values.merge!(row || this.select(:revision, :told_at, :untold).naked.first)[:revision]
    end
end
