# frozen_string_literal: true

module Htmseek
  # A part of the page that a plugin draws
  #
  # id     - "<plugin>.<name>": "authors.people"
  # slot   - where it goes, one of SLOTS
  # script - address of a module that exports mount(element, context) and, if needed, unmount(element)
  # order  - lower comes first
  # replaces - what the page would show by itself and this shows instead, one of REPLACEABLE; nil: nothing
  # domain - the domain it is for, and kinds the kinds of source; nil: everywhere
  class View < Value.define(:id, :slot, :title, :script, icon: nil, order: 100, domain: nil, kinds: nil, replaces: nil)
    SLOTS = %i[page observatory drawer search_panel overview].freeze
    # people - in the drawer: the names of who made a document
    REPLACEABLE = %w[people].freeze

    # @return [Array<String>] what is not possible, in words
    def problems
      [ *("is not named <plugin>.<name>" unless id.to_s.match?(/\A[\w-]+\.[\w-]+\z/)),
        *("has the unknown slot #{slot.inspect}" unless SLOTS.include?(slot)),
        *("replaces #{replaces.inspect}, which is none of #{REPLACEABLE.join(", ")}" unless [ nil, *REPLACEABLE ].include?(replaces)),
        *("has no title" if title.to_s.strip.empty?),
        *("has a script that does not begin with /" unless script.to_s.start_with?("/")),
        *("is for no kind of source: nil means any" if kinds&.empty?) ].map { "The view #{id.inspect} #{it}" }
    end

    # @param collection_domain [String]
    # @param collection_kinds [Array<String>]
    # @return [Boolean] whether a collection like that shows it
    def suits?(collection_domain, collection_kinds)
      [ nil, collection_domain ].include?(domain) && (kinds.nil? || kinds.intersect?(collection_kinds))
    end
  end
end
