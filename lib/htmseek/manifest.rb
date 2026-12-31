# frozen_string_literal: true

module Htmseek
  # What a page has to know of its collection and of what is installed. The page
  # carries it as JSON, and its scripts have no other list of these.
  class Manifest
    # @param collection [#slug, #name, #domain, #public, #ground]
    # @param registry [Registry]
    def initialize(collection, registry: Htmseek.registry)
      @collection = collection
      @registry   = registry
      @ground     = collection.ground
    end

    # @return [Hash] of plain JSON values
    def to_h
      { collection:, views:, facets:, kinds: domain.kinds.map { it.to_h.except(:asked) }, vocabularies:,
        themes:, wording:, longest_question: setting("question_length"), graph_limit: setting("graph_limit") }
    end

    # path: what every address of the collection begins with
    def collection
      slug = @collection.slug
      { slug:, name: @collection.name, domain: @collection.domain, public: @collection.public, path: "/c/#{slug}", answers: @collection.answers_namespace }
    end

    # @return [Hash{Symbol => Array<Hash>}] those of each slot, in their order
    def views
      View::SLOTS.to_h { |slot| [ slot, @registry.views(slot, **@ground).map { it.to_h.slice(:id, :title, :icon, :script, :replaces) } ] }
    end

    def facets = @registry.facets_for(kinds: @ground[:kinds]).map { it.to_h.slice(:key, :label, :type, :narrow, :address) }
    def vocabularies = @registry.vocabularies_for(**@ground).map { it.to_h.except(:open) }
    def themes = @registry.themes.map { it.to_h.slice(:name, :title, :scheme) }

    # @return [Hash] the domain's words, and what the sources say of their texts: corpus, and text, what one is called
    def wording = { **domain.wording.to_h, **@registry.origin_of(kinds: @ground[:kinds]).to_h.slice(:corpus, :text) }

    private

    def setting(key) = Settings.get("core", key, registry: @registry)

    # A collection whose domain is not installed any more is read as a general one
    def domain = @registry.domain(@collection.domain) || Core::GENERAL
  end
end
