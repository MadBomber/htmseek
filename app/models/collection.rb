# Documents that are read, searched and drawn together, in a namespace of HTM
# that no other collection sees
class Collection < HtmseekRecord
  include Placed
  include Revised
  include Words

  LONGEST = 80 # characters of a name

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
    return unless new? || column_changed?(:domain)

    errors.add(:domain, "is not installed") unless reading_domain
    tags_taken.each { errors.add(:base, it) }
  end

  # @return [Array<String>] why the tags that its documents bring have no place of their own, see Htmseek::FreeTags
  def tags_taken = Htmseek::FreeTags.taken(Htmseek::FreeTags.open(domain:, kinds: new? ? [] : kinds))
end
