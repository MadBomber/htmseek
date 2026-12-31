# What a card says of the thing it is about, in words
module Installed::Facts
  module_function

  # @param about [Htmseek::SourceInfo]
  # @param enrichers [Array<Class>] that are told with it
  # @return [Hash{String => String}]
  def source(about, enrichers)
    said({ "Source" => about.description, "You attach" => about.noun,
           "Enrichers" => enrichers.map { enricher(it.about) }.join("; "),
           "When one changes, unless set otherwise" => about.when_changed,
           "When one is deleted, unless set otherwise" => about.when_deleted })
  end

  # @param domain [Htmseek::Domain]
  def domain(domain)
    said({ "Vocabulary" => domain.vocabularies.map(&:title).join(", ").presence || "None: the models name the tags freely",
           "Kinds of name" => domain.kinds.map(&:plural).join(", "),
           "Reference lists" => domain.authorities.values.join(", ") })
  end

  # What a plugin brings that has no card, and the plugins it does not work without
  #
  # @param plugin [Htmseek::Registry::Plugin]
  # @param enrichers [Array<Class>] those that no source card tells
  def rest(plugin, enrichers)
    said({ "Enrichers" => enrichers.map { enricher(it.about) }.join("; "),
           "Facets" => plugin.facets.map(&:label).join(", "),
           "Vocabulary" => plugin.vocabularies.map(&:title).join(", "),
           "Views" => plugin.views.map(&:title).join(", "),
           "Tables" => plugin.tables.map { "#{it.prefix}_*" }.join(", "),
           "Needs" => plugin.needs.map { "htmseek-#{it}" }.join(", ") })
  end

  # @param about [Htmseek::EnricherInfo]
  # @return [String] its title, and what it needs
  def enricher(about)
    title, domain, extension = about.to_h.values_at(:title, :needs_domain, :needs_extension)
    needs = [ ("the #{domain} domain" if domain), ("the #{extension} extension" if extension) ].compact
    needs.empty? ? "“#{title}”" : "“#{title}”, which needs #{needs.to_sentence}"
  end

  # @return [Hash] without what there is nothing to say of
  def said(facts) = facts.reject { |_, words| words.empty? }
end
