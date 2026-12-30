# frozen_string_literal: true

module Htmseek
  # The documents of a collection, for a plugin to read what they say beside their texts. A facet's +means:+
  # and +ids:+ are given the collection and make one with Library.of; a controller has search.documents.
  #
  #   library = Htmseek::Library.of(collection)
  #   library.people           # => { 12 => [#<Htmseek::Person name="Ann Lee" places=["Oslo"]>], ... }
  #   library.cards([12, 7])   # => [#<Card id=7 date=... title="..." people=[...]>, #<Card id=12 ...>]
  #   library.keep(:authors) { Authors.new(library.people) }
  #
  # The tables it reads are the core's own, and may change.
  class Library
    # What a document says of itself, without its text. date: Date or nil; people: Array<Htmseek::Person>
    Card = Data.define(:id, :date, :title, :people)

    # @param collection [::Collection] as the core hands it over
    # @return [Library]
    def self.of(collection) = new(collection)

    # @param people [Array<Hash>, nil] as a document keeps them
    # @return [Array<Htmseek::Person>]
    def self.persons(people) = people.to_a.map { Person.new(name: it["name"], places: it["places"].to_a) }

    # @param collection [::Collection]
    # @param revision [Integer] of the collection, which what is kept is of
    def initialize(collection, revision: collection.revision)
      @collection = collection
      @revision   = revision
    end

    # @return [Hash{Integer => Array<Htmseek::Person>}] who made each document that a search can find; one that
    #   names nobody is left out. Read by one statement
    def people
      rows = HTM.db[:htmseek_documents].where(collection_id: @collection.id, forgotten_at: nil, id: remembered(@collection.namespace)).select_map([ :id, Sequel.lit("details->'people'").as(:people) ])
      rows.filter_map { |id, people| [ id, Library.persons(people) ] unless people.to_a.empty? }.to_h
    end

    # @param ids [Array<Integer>] documents; those of another collection, and forgotten ones, are left out
    # @return [Array<Card>] by their numbers. Read by one statement, without the texts
    def cards(ids)
      rows = ::Document.live.where(collection_id: @collection.id, id: ids).order(:id).select(:id, :date, :title, Sequel.lit("details->'people'").as(:people)).naked.all
      rows.map { Card.new(**it, people: Library.persons(it[:people])) }
    end

    # What is worked out of the whole collection: made once, and kept until the collection changes
    #
    # @param name [Object] of what it is
    # @yieldreturn [Object]
    # @return [Object]
    def keep(name, &) = ResultSet::Asking::ANSWERS[@collection].at(@revision).keep([ :plugins, name ], &)

    private

    # @return [Sequel::Dataset] the documents that a memory of their current text names: those that HTM
    #   counts. One that waits for its first import, or whose text another has, is found by no search
    def remembered(namespace)
      current = HTM.db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
      current.join(:nodes, { id: Sequel[:htmseek_pieces][:node_id], deleted_at: nil, namespace: })
             .where(Sequel.lit("(nodes.metadata ->> 'document_id')::bigint = htmseek_versions.document_id"))
             .select(Sequel[:htmseek_versions][:document_id])
    end
  end
end
