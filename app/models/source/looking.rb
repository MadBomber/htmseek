# Where a source looks, and what for. After somebody has changed that, what is missing
# may be there all the same: no document is taken for gone until a person has said so,
# or a reading has found everything.
module Source::Looking
  BESIDE = %w[when_changed when_deleted reading_minutes reading_megabytes relook_limit].freeze # settings that do not decide what is listed

  # @return [String, nil] of its place and its settings, also those of the whole installation; nil without its plugin
  def looks_for
    about = plugin&.about or return
    Digest::SHA256.hexdigest(JSON.generate([ kind, where, settings.except(*BESIDE, about.limit_setting) ]))
  end

  # What it could not take may go well with other settings, or with another version of its plugin
  #
  # @param looks [String] as looks_for
  # @return [String]
  def asks_with(looks) = [ looks, *Htmseek.registry.version_of(kind) ].join(" ")

  # @param looks [String] as looks_for
  # @return [Boolean] whether that is another than when its losses were settled last
  def looks_elsewhere?(looks = looks_for) = !read_with.nil? && read_with != looks

  # @param reading [Reading] that goes on
  # @return [Boolean] whether a person has to look at every loss
  def wary_of?(reading) = looks_elsewhere?(reading.read_with) || !held_reading.nil?

  # What a reading did not find, it has no more: somebody has said so, or nothing was missing
  #
  # @param reading [Reading]
  # @return [void]
  def settle_losses(reading)
    this.update(read_with: reading.read_with)
    refresh
  end

  # After a reading. Nothing is settled by one that left something open. Nor by one whose listing was not
  # complete, but for a source that never said of any listing that it is: more than that it does not tell.
  #
  # @param reading [Reading] that is finished
  # @return [void]
  def settle_after(reading)
    complete = reading.complete
    this.update(listed_all_at: reading.finished_at) if complete
    settle_losses(reading) if read_with.nil? || (reading.settled? && (complete || listed_all_at.nil?))
  end

  # @param plugin [Class] of its kind
  # @return [void]
  # @raise [Htmseek::Unavailable] when its place cannot be read, or may not be any more
  def check_place(plugin = self.plugin)
    problem = plugin.check(where).first or return
    raise Htmseek::Unavailable, "#{plugin.about.where_label}: #{problem}"
  end
end
