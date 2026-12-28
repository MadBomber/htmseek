# frozen_string_literal: true

module Htmseek
  # A part of the page that a plugin draws
  #
  # id     - "<plugin>.<name>": "authors.people"
  # slot   - where it goes, one of SLOTS
  # script - address of a module that exports mount(element, context) and, if needed, unmount(element)
  # order  - lower comes first
  # domain - the domain it is for, and kinds the kinds of source; nil: everywhere
  class View < Data.define(:id, :slot, :title, :icon, :script, :order, :domain, :kinds)
    SLOTS = %i[page observatory drawer search_panel].freeze

    DEFAULTS = { icon: nil, order: 100, domain: nil, kinds: nil }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)

    # @param collection_domain [String]
    # @param collection_kinds [Array<String>]
    # @return [Boolean] whether a collection like that shows it
    def suits?(collection_domain, collection_kinds)
      [ nil, collection_domain ].include?(domain) && (kinds.nil? || kinds.intersect?(collection_kinds))
    end
  end
end
