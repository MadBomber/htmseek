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
  def settings = Htmseek::Settings.section(kind, source: self)

  POLICIES = %w[when_changed when_deleted].freeze

  # What becomes of a document that has changed there, or is gone
  #
  # @param key [String] one of POLICIES
  # @return [String] its own choice, else that of its kind
  def policy(key) = settings.fetch(key)

  # @return [String] what becomes of documents that it has no more, as part of a sentence
  def fate = policy("when_deleted") == "forget" ? "those that no other source lists are forgotten" : "they are kept, and marked as gone from this source"

  # Its own choice, for a form: nil when it goes by the settings of its kind.
  # Nothing given means that.
  POLICIES.each do |key|
    define_method(key) { overrides.to_h[key] }
    define_method(:"#{key}=") { |choice| self.overrides = overrides.to_h.except(key).merge({ key => choice.presence }.compact) }
  end

  # @return [Integer, nil] how many new documents one reading takes; nil: all
  def limit = plugin&.about&.limit(settings)

  # @param number [Integer, String] for this source only
  def limit=(number)
    key = plugin&.about&.limit_setting or return
    self.overrides = overrides.to_h.merge(key => Integer(number, exception: false) || number)
  end

  # What a form gives of this source's own settings, see Htmseek::Settings::Overrides.
  #
  # @param given [Hash] key => text; empty: as the installation has it
  def own_settings=(given)
    return unless installed?

    self.overrides = Htmseek::Settings::Overrides.merge(Htmseek::Settings.find(kind), overrides.to_h, given.to_h.stringify_keys)
  end
end
