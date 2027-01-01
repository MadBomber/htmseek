# frozen_string_literal: true

require_relative "core/themes"
require_relative "core/memories"

module Htmseek
  # What HTMseek brings itself, registered as a plugin does it: there is no
  # second way for what is built in.
  module Core
    SETTINGS   = Plugins::APP_ROOT.join("config/settings.yml")
    MIGRATIONS = Plugins::APP_ROOT.join("db/htmseek")

    # HTM's own profile "general": any document, no reference lists
    GENERAL = Domain.new(
      name: "general", title: "General", profiles: %w[general],
      kinds: [
        EntityKind.new(type: "person",       label: "Person",       plural: "People",        place: 1),
        EntityKind.new(type: "organization", label: "Organization", plural: "Organizations", place: 2),
        EntityKind.new(type: "location",     label: "Place",        plural: "Places",        place: 3),
        EntityKind.new(type: "product",      label: "Product",      plural: "Products",      place: 4),
        EntityKind.new(type: "event",        label: "Event",        plural: "Events",        place: 5)
      ],
      wording: Wording.new(mentions: "people, organizations, places, products and events")
    )

    # The attached sources a document came from. A plugin's Document does not have
    # them: the core adds source_ids to the facets it stores, and this reads the
    # stored document. Whoever shows the ids looks up the names.
    SOURCE = Facet.new(key: "source", label: "Source", type: :list, narrow: true,
                       read: ->(document) { document.facets["source_ids"]&.map(&:to_s) })

    # What a document does not have: the keys of its facets without a value, and "date". The core writes it on
    # every memory (Memory::Draft). It is no column of its own and no plugin's: each facet has its line "none",
    # whose address is facet.lacks.<key>. So it is known to who asks HTM, and to nobody else.
    LACKS   = Facet.new(key: "lacks", label: "Without", type: :list)
    NO_DATE = "date"

    # @param registry [Registry]
    # @return [Registry] the same
    def self.register(registry)
      registry.register("core", title: "HTMseek", role: "General documents, the memories of the htm command, the light and the dark theme") do |core|
        core.domain GENERAL
        THEMES.each { core.theme it }
        core.facets SOURCE
        core.settings SETTINGS
        core.source Memories
        core.settings Memories::SETTINGS
        core.tables prefix: Tables::RESERVED, migrations: MIGRATIONS
      end
      registry
    end
  end
end
