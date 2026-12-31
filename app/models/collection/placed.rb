# Where a collection is in HTM: a namespace for its documents, another for what
# the robots keep about it, and both with its domain
module Collection::Placed
  extend ActiveSupport::Concern

  class_methods do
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
  def within(&) = readable { Htmseek::FreeTags::Here.within(self) { HTM.with_namespace(namespace, &) } }

  # @return [Array<Htmseek::Vocabulary>] those to which anybody may add a term, by its domain and the kinds of its
  #   sources. Asked once for this record: a source that is attached later is seen by the next, or after refresh
  def open_vocabularies = @open_vocabularies ||= Htmseek::FreeTags.open(**ground)

  def refresh
    @open_vocabularies = nil
    super
  end

  # Does the block where the robots keep what they wrote about it
  def answers(&) = readable { HTM.with_namespace(answers_namespace, &) }

  # @param robot [String]
  # @return [HTM]
  def memory(robot) = readable { HTM.new(robot_name: robot, namespace:) }

  # In the same transaction: a collection is never read with another domain
  def after_create
    super
    [ namespace, answers_namespace ].each { HTM::Domain.assign(it, reading_domain.profiles) }
  end

  private
    # HTM raises for a profile it cannot find, so a domain that is gone has a stand-in
    def readable
      Htmseek::StandIns.make(namespace) unless reading_domain
      yield
    end

    # For good: a new name later changes none of this
    def settle
      self.slug              ||= self.class.free_slug(name)
      self.namespace         ||= "htmseek/#{slug}"
      self.answers_namespace ||= "#{namespace}/answers"
    end
end
