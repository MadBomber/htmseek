# What a source must be, and whether its place can be read
module Source::Checked
  def before_validation
    self.name  = name.to_s.strip
    self.where = where.to_s.strip
    super
  end

  # Saving its own values drops those it can no longer have
  def before_save
    self.overrides = Htmseek::Settings::Overrides.kept(Htmseek::Settings.find(kind), overrides.to_h) if installed? && (new? || column_changed?(:overrides))
    super
  end

  def validate
    super
    validates_presence :name
    validates_max_length Source::LONGEST, :name
    validates_unique(:name, message: "belongs to another source of this collection") { |all| all.where(collection_id:) }
    validates_includes Source::INTERVALS.values, :every_hours, message: "is not one of the choices"
    plugin ? validate_place : errors.add(:kind, "is not installed")
  end

  private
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
      Htmseek::Settings::Overrides.problems(Htmseek::Settings.find(kind), new_overrides).each { errors.add(:base, it.humanize) }
    end

    # @return [Hash] what somebody gives it now; what it held before is not judged again
    def new_overrides
      held = new? ? {} : initial_value(:overrides).to_h
      overrides.to_h.reject { |key, value| held[key] == value }
    end
end
