# What is installed, as the Plugins page shows it: a card for each thing that a
# plugin brings, under one of four headings, and where each is used.
class Installed
  # One thing that a plugin brings
  #
  # role     - "source", "domain", "theme", "extension" or "plugin"
  # use      - where it is used, a few words
  # facts    - Hash{String => String}: what it brings => the names of it
  # sections - Array of Htmseek::Section: the settings that are its own
  Card = Data.define(:title, :gem, :role, :use, :facts, :sections)

  # What is in use and not installed
  #
  # what  - :source (a kind of source) or :domain
  # name  - as it was registered
  # users - Array of the names of the sources, or of the collections
  Missing = Data.define(:what, :name, :users) do
    # @return [String] what is gone, and what that means
    def sentence
      thing, are, effect = what == :source ? [ "#{name} sources", "read", "not " ] : [ "the domain #{name}", "read as General", "" ]
      verb = users.one? ? "is" : "are"
      "The plugin of #{thing} is not installed: #{users.to_sentence} #{verb} #{effect}#{are}."
    end
  end

  HEADINGS = { "Sources" => :sources, "Domains" => :domains, "Themes" => :themes, "Extensions" => :extensions, "Also installed" => :others }.freeze

  # @param registry [Htmseek::Registry]
  # @param usage [Installed::Usage]
  # @param idle [Hash{String => String}] see Htmseek::Plugins.idle
  def initialize(registry:, usage: Usage.new, idle: Htmseek::Plugins.idle)
    @registry = registry
    @usage    = usage
    @idle     = idle
  end

  # @return [Hash{String => Array<Card>}] heading => its cards; "Also installed" only when there is any
  def groups
    sorted = HEADINGS.transform_values { |kind| bundles.flat_map(&kind) }
    sorted.reject { |heading, cards| heading == "Also installed" && cards.empty? }
  end

  # @return [Array<Missing>] the sources and collections whose plugin is gone
  def missing = lacking(:source, @usage.sources) { @registry.source(it) } + lacking(:domain, @usage.domains) { @registry.domain(it) }

  # @return [Array<String>] of each plugin that Bundler installed and HTMSEEK_PLUGINS did not let in: that, and why
  def idle = @idle.values

  # @return [Array<String>] what does not go together quite, see Htmseek::Registry#warnings
  def warnings = @registry.warnings

  private
    def bundles = @bundles ||= @registry.plugins.map { Bundle.new(it, @usage) }

    def lacking(what, used) = used.reject { |name, _| yield name }.map { |name, use| Missing.new(what:, name:, users: use.names) }
end
