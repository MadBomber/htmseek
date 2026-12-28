# Documents that are read, searched and drawn together, in a namespace of HTM
# that no other collection sees
class Collection < HtmseekRecord
  LONGEST = 80 # characters of a name

  one_to_many :sources, order: :name
  one_to_many :documents

  dataset_module do
    def by_name = order(Sequel.function(:lower, :name))

    # @param person [User, nil] nil: a visitor
    def open_to(person) = person ? self : where(public: true)
  end

  class << self
    # @param name [String]
    # @param domain [String] of the registry
    # @param public [Boolean] whether visitors may read it
    # @return [Collection]
    # @raise [Sequel::ValidationFailed]
    def start(name:, domain:, public: false) = create(name:, domain:, public:)

    # @param slug [String]
    # @param person [User, nil]
    # @return [Collection, nil] nil also for one that is private, to a visitor
    def visible(slug, person) = open_to(person).first(slug:)

    # @param name [String]
    # @return [String] what it is called in addresses, not taken yet
    def free_slug(name)
      wanted = name.to_s.parameterize.presence || "collection"
      taken  = where(Sequel.like(:slug, "#{wanted}%")).select_map(:slug)
      return wanted unless taken.include?(wanted)

      (2..).lazy.map { "#{wanted}-#{it}" }.find { !taken.include?(it) }
    end
  end

  # Does the block where its documents are
  def within(&) = HTM.with_namespace(namespace, &)

  # Does the block where the robots keep what they wrote about it
  def answers(&) = HTM.with_namespace(answers_namespace, &)

  # @param robot [String]
  # @return [HTM]
  def memory(robot) = HTM.new(robot_name: robot, namespace:)

  # Says that its memory is another now: whoever keeps what they read of it reads again
  #
  # @return [Integer] the new revision
  def changed! = self[:revision] = this.returning(:revision).update(revision: Sequel[:revision] + 1).first[:revision]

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
    errors.add(:domain, "is not installed") unless reading_domain
  end

  # In the same transaction: a collection is never read with another domain
  def after_create
    super
    [ namespace, answers_namespace ].each { HTM::Domain.assign(it, reading_domain.profiles) }
  end

  private
    # Its place in HTM, for good: a new name later changes none of this
    def settle
      self.slug              ||= self.class.free_slug(name)
      self.namespace         ||= "htmseek/#{slug}"
      self.answers_namespace ||= "#{namespace}/answers"
    end
end
