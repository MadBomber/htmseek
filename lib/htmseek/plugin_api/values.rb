# frozen_string_literal: true

# What goes back and forth between the core, the sources and the enrichers
module Htmseek
  # A source as it is attached to a collection: all that a source class is told
  #
  # settings - Hash of its settings section, String keys
  class Attached < Value.define(:id, :name, :where, settings: {}, last_read_at: nil); end

  # One document in a listing
  #
  # key      - its name in the source, never changing: a PMID, an address, a path
  # stamp    - any String that differs when the document may differ; nil: fetch to find out
  # document - the Document, when the listing brings it already
  # gone     - the source says that it no longer exists
  class Entry < Value.define(:key, stamp: nil, document: nil, gone: false); end

  # What is there now. complete: only when everything is listed, so that a
  # document that is missing is gone.
  class Listing < Value.define(:entries, :complete); end

  # A document as fetched. Nobody changes it, the core neither: what the core
  # adds, such as document_id and source_ids, goes into a Hash of its own that it
  # makes from the facets.
  #
  # facets  - Hash: key of a declared Facet => value of its type
  # details - Hash of anything else worth keeping, plain JSON values
  class Document < Value.define(:title, :text, address: nil, date: nil, facets: {}, people: [], terms: [], links: [], details: {}); end

  # Who made a document, and where they work
  class Person < Value.define(:name, places: []); end

  # A term of a Vocabulary, by its code there
  class Term < Value.define(:vocabulary, :code, :name); end

  # From one document to another. to: the other one's key
  class Link < Value.define(:to, kind: nil); end

  # What an enricher found. nil: leave that as it is
  class Enrichment < Value.define(facets: nil, terms: nil, people: nil, details: nil); end

  # A document as an enricher gets it. id: what its answer is filed under
  class Stored < Value.define(:id, :kind, :key, :title, :text, facets: {}, people: [], details: {}); end
end
