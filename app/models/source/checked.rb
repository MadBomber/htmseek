# What a source must be, and whether its place can be read
module Source::Checked
  def before_validation
    self.name  = name.to_s.strip
    self.where = where.to_s.strip
    paced
    super
  end

  # Saving its own values drops those it can no longer have
  def before_save
    self.overrides = Htmseek::Settings::Overrides.kept(Htmseek::Settings.find(kind), overrides.to_h) if installed? && (new? || column_changed?(:overrides))
    self[:every_hours] = (every_minutes / 60r).ceil # only an earlier version reads it
    look_again if last_read_at && !new? && %i[where overrides].any? { column_changed?(it) }
    super
  end

  def validate
    super
    validates_presence :name
    validates_max_length Source::LONGEST, :name
    validates_unique(:name, message: "belongs to another source of this collection") { |all| all.where(collection_id:) }
    errors.add(:base, "How often it is read is not one of the choices") if odd_interval?
    validate_place if place_changed?
    validate_overrides if installed?
    tags_taken.each { errors.add(:base, it) } if new? && collection
  end

  private
    # @return [Array<String>] why the tags that its documents bring have no place of their own, see Htmseek::FreeTags
    def tags_taken = Htmseek::FreeTags.taken(Htmseek::FreeTags.open(domain: collection.domain, kinds: [ kind ]))

    # What it has already stays, also when its plugin lets nobody choose it any more: see Source::Timed#interval
    def odd_interval? = (new? || column_changed?(:every_minutes)) && !interval_choices.value?(every_minutes)

    # What was a place once may be none now, as a disk that is not mounted. That is
    # for its next reading to say, and nothing that is only paused has to be refused for it
    def place_changed? = new? || %i[kind where].any? { column_changed?(it) }

    # It is not known what an earlier version read it with, but it is another now. And what went wrong with the settings of
    # before may go well with these, whatever they are
    def look_again
      self.read_with  ||= "" if looks_changed?
      self.next_read_at = Time.current if failures.positive?
      self.failures     = 0
    end

    # @return [Boolean] whether another place or other settings decide what it lists, see Source::Looking
    def looks_changed? = column_changed?(:where) || (column_changed?(:overrides) && listing(overrides) != listing(initial_value(:overrides)))

    def listing(own) = own.to_h.except(*Source::Looking::BESIDE, plugin&.about&.limit_setting)

    def validate_place
      return errors.add(:kind, "is not installed") unless plugin

      label = plugin.about.where_label
      plugin.check(where).each { errors.add(:base, place_problem(label, it)) }
      errors.add(:base, "#{label} is where this collection keeps its own documents. Attach it to another collection") if Htmseek::Core::Memories.circular?(self)
      errors.add(:base, "#{label} belongs to a source that is already here") if place_taken?
    end

    # What is wrong with a place begins with what the plugin calls it, as the field of the form does
    #
    # @param problem [String] the rest of a sentence, "must be ...", or a whole one
    # @return [String]
    def place_problem(label, problem) = problem.match?(/\A[[:upper:]]/) ? "#{label}: #{problem}" : "#{label} #{problem}"

    # @return [Boolean] whether another source of the collection reads the same place
    def place_taken?
      own = plugin.place(where)
      Source.where(collection_id:, kind:).exclude(id: id || 0).select_map(:where).any? { plugin.place(it) == own }
    end

    def validate_overrides
      Htmseek::Settings::Overrides.problems(Htmseek::Settings.find(kind), new_overrides).each { errors.add(:base, it.humanize) }
    end

    # @return [Hash] what somebody gives it now; what it held before is not judged again
    def new_overrides
      held = new? ? {} : initial_value(:overrides).to_h
      overrides.to_h.reject { |key, value| held[key] == value }
    end
end
