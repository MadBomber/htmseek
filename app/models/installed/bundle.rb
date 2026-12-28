# The cards of one plugin. What has no card of its own, such as facets, views and
# settings, is told on one of them, its home; so each thing is told once.
class Installed::Bundle
  Card = Installed::Card

  # @param plugin [Htmseek::Registry::Plugin]
  # @param usage [Installed::Usage]
  def initialize(plugin, usage)
    @plugin = plugin
    @usage  = usage
  end

  # @return [Array<Card>]
  def sources = @plugin.sources.map { source_card(it) }

  # @return [Array<Card>]
  def domains = @plugin.domains.map { card(it, it.title, "domain", picked(it.name), Installed::Facts.domain(it)) }

  # @return [Array<Card>] one for all of its themes, or none
  def themes
    themes = @plugin.themes
    return [] if themes.empty?

    facts = { "Themes" => themes.map { "#{it.title} (#{it.scheme})" }.join(", ") }
    [ card(:themes, themes.map(&:title).to_sentence, "theme", "in the theme switch", facts) ]
  end

  # @return [Array<Card>]
  def extensions = @plugin.extensions.map { card(it, it.title, "extension", "in every collection", {}) }

  # @return [Array<Card>] one for what no other card can tell, or none
  def others
    return [] if home || leftovers.all?(&:empty?)

    [ Card.new(title: @plugin.title, gem: @plugin.gem, role: "plugin", use: "", facts: with_leftovers({}), sections: other_sections) ]
  end

  private
    # @return [Object, nil] whose card tells the rest; nil for the core, whose rest is no domain's
    def home
      return if @plugin.gem == "core"

      @plugin.sources.first || @plugin.extensions.first || @plugin.domains.first
    end

    def card(thing, title, role, use, facts, sections: [])
      at_home = thing == home
      Card.new(title:, gem: @plugin.gem, role:, use:, facts: at_home ? with_leftovers(facts) : facts, sections: at_home ? sections + other_sections : sections)
    end

    def source_card(source)
      about = source.about
      facts = Installed::Facts.source(about, enrichers_of(source))
      card(source, about.title, "source", attached(about.kind), facts, sections: [ @plugin.source_settings(about) ])
    end

    # An enricher is told with the first source that it works on, else at home
    #
    # @param source [Class]
    # @return [Array<Class>]
    def enrichers_of(source) = @plugin.enrichers.select { told_with(it) == source }

    def told_with(enricher)
      kinds = enricher.about.kinds
      @plugin.sources.find { !kinds || kinds.include?(it.about.kind) } || home
    end

    def with_leftovers(facts)
      rest = Installed::Facts.rest(@plugin, @plugin.sources.empty? ? @plugin.enrichers : [])
      facts.merge(rest) { |_, own, more| "#{own}; #{more}" }
    end

    def other_sections = @plugin.sections.reject { @plugin.kinds.include?(it.name) }

    def leftovers = [ @plugin.enrichers, @plugin.facets, @plugin.views, @plugin.vocabularies, @plugin.tables, other_sections ]

    def attached(kind)
      use = @usage.sources.fetch(kind, Installed::Usage::NONE)
      return "not attached yet" if use.times.zero?

      "attached #{counted(use.times, "time")} in #{counted(use.collections, "collection")}"
    end

    def picked(domain)
      times = @usage.domains.fetch(domain, Installed::Usage::NONE).times
      times.zero? ? "not picked yet" : "picked by #{counted(times, "collection")}"
    end

    def counted(number, noun) = "#{number} #{noun.pluralize(number)}"
end
