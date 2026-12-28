# What the plugin of a source's kind says of it, and its settings
module Source::Configured
  # @return [Class] of the plugin; nil when it is not installed
  def plugin = Htmseek.registry.source(kind)

  # @return [Boolean] whether it can be read; without its plugin it is only shown
  def installed? = !plugin.nil?

  # @return [Htmseek::Attached]
  def attached = Htmseek::Attached.new(id:, name:, where:, settings:, last_read_at:)

  # @return [Htmseek::Source] what does the reading
  def reader = plugin.new(attached)

  # @return [Hash{String => Object}] the settings of its kind, with its own in their place
  def settings = Htmseek::Settings.section(kind, source: self).merge(overrides.to_h)

  # @return [Integer, nil] how many new documents one reading takes; nil: all
  def limit = plugin&.about&.limit(settings)

  # @param number [Integer, String] for this source only
  def limit=(number)
    key = plugin&.about&.limit_setting or return
    self.overrides = overrides.to_h.merge(key => Integer(number, exception: false) || number)
  end
end
