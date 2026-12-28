# frozen_string_literal: true

# What goes back and forth between the core, the sources and the enrichers
module Htmseek
  # A source as it is attached to a collection: all that a source class is told
  #
  # settings - Hash of its settings section, String keys
  class Attached < Data.define(:id, :name, :where, :settings, :last_read_at)
    DEFAULTS = { settings: {}.freeze, last_read_at: nil }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)
  end

  # One document in a listing
  #
  # key      - its name in the source, never changing: a PMID, an address, a path
  # stamp    - any String that differs when the document may differ; nil: fetch to find out
  # document - the Document, when the listing brings it already
  # gone     - the source says that it no longer exists
  class Entry < Data.define(:key, :stamp, :document, :gone)
    DEFAULTS = { stamp: nil, document: nil, gone: false }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)
  end

  # What is there now. complete: only when everything is listed, so that a
  # document that is missing is gone.
  Listing = Data.define(:entries, :complete)

  # A document as fetched
  #
  # facets  - Hash: key of a declared Facet => value of its type
  # details - Hash of anything else worth keeping, plain JSON values
  class Document < Data.define(:title, :text, :address, :date, :facets, :people, :terms, :links, :details)
    DEFAULTS = { address: nil, date: nil, facets: {}.freeze, people: [].freeze, terms: [].freeze, links: [].freeze, details: {}.freeze }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)
  end

  # Who made a document, and where they work
  class Person < Data.define(:name, :places)
    def initialize(name:, places: []) = super
  end

  # A term of a Vocabulary, by its code there
  Term = Data.define(:vocabulary, :code, :name)

  # From one document to another. to: the other one's key
  class Link < Data.define(:to, :kind)
    def initialize(to:, kind: nil) = super
  end

  # What an enricher found. nil: leave that as it is
  class Enrichment < Data.define(:facets, :terms, :people, :details)
    def initialize(facets: nil, terms: nil, people: nil, details: nil) = super
  end

  # A document as an enricher gets it. id: what its answer is filed under
  class Stored < Data.define(:id, :kind, :key, :title, :text, :facets, :people, :details)
    DEFAULTS = { facets: {}.freeze, people: [].freeze, details: {}.freeze }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)
  end
end
