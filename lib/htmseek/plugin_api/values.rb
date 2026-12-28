# frozen_string_literal: true

# What goes back and forth between the core, the sources and the enrichers
module Htmseek
  # What fetch returns instead of a Document that is as it was when it was last
  # asked for. Until step 6.2 is done that fails the document.
  UNCHANGED = :unchanged

  # What the core has written down about one key of a source
  #
  # stamp    - of its last listing
  # note     - what the source gave with its Entry or Document
  # asked_at - Time when it was last fetched; nil: that is not known
  # gone     - whether it was gone from the source then
  class KnownEntry < Value.define(stamp: nil, note: nil, asked_at: nil, gone: false); end

  # A source as it is attached to a collection: all that a source class is told
  #
  # settings - Hash of its settings section, String keys
  # known    - Hash: key => KnownEntry, of all that it has listed before. Empty until step 6.2 is
  #            done, and always at the first reading: a source must do without
  class Attached < Value.define(:id, :name, :where, settings: {}, last_read_at: nil, known: {}); end

  # One document in a listing
  #
  # key      - its name in the source, never changing: a PMID, an address, a path
  # stamp    - any String that differs when the document may differ; nil: fetch to find out
  # document - the Document, when the listing brings it already
  # gone     - the source says that it no longer exists
  # note     - see Note; nil: none. Not kept until step 6.2 is done
  # doubt    - why the source cannot say now whether it is there, in words; nil: it can.
  #            Not looked at until step 6.2 is done
  class Entry < Value.define(:key, stamp: nil, document: nil, gone: false, note: nil, doubt: nil)
    # @return [Array<String>] what is not possible, in words
    def problems = [ *Note.problems(note), *doubt_problems ].map { "The entry #{key.inspect} #{it}" }

    private

    def doubt_problems
      return [] if doubt.nil?
      return [ "has a doubt that is no reason in words" ] unless doubt.is_a?(String) && !doubt.strip.empty?

      gone ? [ "is in doubt and gone at once" ] : []
    end
  end

  # What is there now. complete: only when everything is listed, so that a
  # document that is missing is gone.
  class Listing < Value.define(:entries, :complete); end

  # A document as fetched. Nobody changes it, the core neither: what the core
  # adds, such as document_id and source_ids, goes into a Hash of its own that it
  # makes from the facets.
  #
  # facets  - Hash: key of a declared Facet => value of its type
  # details - Hash of anything else worth keeping, plain JSON values
  # note    - see Note; nil: none. Not kept until step 6.2 is done
  class Document < Value.define(:title, :text, address: nil, date: nil, facets: {}, people: [], terms: [], links: [], details: {}, note: nil)
    # @return [Array<String>] what is not possible, in words
    def problems = Note.problems(note).map { "The document #{title.inspect} #{it}" }
  end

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
