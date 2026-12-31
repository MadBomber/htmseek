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
  def domains
    @plugin.domains.map { told(it, card(title: it.title, role: "domain", use: @usage.picked(it.name), facts: Installed::Facts.domain(it))) }
  end

  # @return [Array<Card>] one for all of its themes, or none
  def themes
    themes = @plugin.themes
    return [] if themes.empty?

    facts = { "Themes" => themes.map { "#{it.title} (#{it.scheme})" }.join(", ") }
    [ told(:themes, card(title: themes.map(&:title).to_sentence, role: "theme", use: "in the theme switch", facts:)) ]
  end

  # @return [Array<Card>]
  def extensions = @plugin.extensions.map { told(it, card(title: it.title, role: "extension", use: "in every collection", facts: {})) }

  # @return [Array<Card>] one for what no other card can tell, or none
  def others
    return [] if home || leftovers.all?(&:empty?)

    [ card(title: @plugin.title, role: "plugin", use: "", facts: with_leftovers({}), sections: other_sections) ]
  end

  private
    # @return [Object, nil] whose card tells the rest; nil for the core, whose rest is no domain's
    def home
      return if @plugin.gem == "core"

      @plugin.sources.first || @plugin.extensions.first || @plugin.domains.first
    end

    def card(**said) = Card.new(gem: @plugin.gem, sections: [], **said)

    # @return [Card] with what has no card of its own, when this one is the home
    def told(thing, card)
      told_more = card.with(facts: with_leftovers(card.facts), sections: card.sections + other_sections)
      { home => told_more }.fetch(thing, card)
    end

    def source_card(source)
      about = source.about
      facts = Installed::Facts.source(about, enrichers_of(source))
      told(source, card(title: about.title, role: "source", use: @usage.attached(about.kind), facts:, sections: [ @plugin.source_settings(about) ]))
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

    def leftovers = [ @plugin.enrichers, @plugin.facets, @plugin.views, @plugin.vocabularies, @plugin.tables, @plugin.needs, other_sections ]
end
