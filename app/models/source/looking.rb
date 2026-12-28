# Where a source looks, and what for. After somebody has changed that, what is missing
# may be there all the same: no document is taken for gone until a person has said so.
module Source::Looking
  BESIDE = %w[when_changed when_deleted reading_minutes reading_megabytes].freeze # settings that do not decide what is listed

  # @return [String] of its place and its settings, also those of the whole installation
  def looks_for = Digest::SHA256.hexdigest(JSON.generate([ kind, where, settings.except(*BESIDE, plugin.about.limit_setting) ]))

  # @return [Boolean] whether that is another than when its losses were settled last
  def looks_elsewhere? = !read_with.nil? && read_with != looks_for

  # What a reading did not find, it has no more: somebody has said so, or nothing was missing
  #
  # @param reading [Reading]
  # @return [void]
  def settle_losses(reading)
    this.update(read_with: reading.read_with)
    refresh
  end

  # After a reading. A listing that is not complete says little of what is missing, unless this
  # source never has another.
  #
  # @param reading [Reading] that is finished
  # @return [void]
  def settle_after(reading)
    return if reading.held || (looks_elsewhere? && !reading.complete && last_complete_before(reading))

    settle_losses(reading) unless read_with == reading.read_with
  end

  # @raise [Htmseek::Unavailable] when its place cannot be read, or may not be any more
  def check_place
    problem = plugin.check(where).first or return
    raise Htmseek::Unavailable, "#{plugin.about.where_label}: #{problem}"
  end

  private
    # @return [Boolean] whether the reading that was finished before was complete
    def last_complete_before(reading)
      number = reading.id
      readings_dataset.finished.where { id < number }.get(:complete)
    end
end
