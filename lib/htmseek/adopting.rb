# frozen_string_literal: true

require "fileutils"

module Htmseek
  # Takes documents that were kept elsewhere before into a collection, with the memories that HTM has of
  # them already: a plugin whose documents are older than the collections says what there was, as plain
  # values, and the core writes it down. The memories stay as they are, with the same numbers, so that
  # links and kept answers stay right. Everything can be done again: what is there is left alone.
  #
  #   adopting = Htmseek::Adopting.new(collection: { slug: "old-ones", name: "Old ones", domain: "general", public: true,
  #                                                  namespace: "old-ones", answers_namespace: "old-ones-answers" }, kind: "shelf")
  #   report   = adopting.call(sources: [ Htmseek::Adopting::Source.new(ref: 7, name: "Hall", where: "hall") ],
  #                            documents: [ Htmseek::Adopting::Document.new(key: "ferns", title: "Ferns", text: "They like shade.", memory: 41) ],
  #                            listings: [ Htmseek::Adopting::Listed.new(source: 7, key: "ferns", at: Time.now) ])
  #   report.counts   # => { sources: 1, documents: 1, listings: 1, readings: 0 }
  #
  # The models and tables it writes are the core's own, and may change; this is what a plugin calls instead.
  # A plugin requires "htmseek/adopting" itself, as it is loaded before the core is.
  class Adopting
    # Something else is where this should be. The message says what to do.
    class Refused < StandardError
      class << self
        # A collection has the name or the address, in another namespace
        #
        # @param wanted [String] the namespace that the memories are in
        # @param name [String] and slug: and namespace: of the other collection
        # @return [Refused]
        def by_hand(wanted, name:, slug:, namespace:)
          new(<<~WORDS)
            Nothing was taken over. The collection "#{name}" (/c/#{slug}) was made by hand, in the namespace #{namespace}, and the documents from before are in #{wanted}.
            Give it another name and address, then do this again:
            bin/rails runner 'Collection.first(slug: "#{slug}").update(name: "#{name} 2", slug: "#{::Collection.free_slug(slug)}")'
          WORDS
        end

        # The namespace is that of a collection which is not the one asked for
        #
        # @param wanted [Hash] slug:, name: and namespace: as they were asked for
        # @param kind [String]
        # @param name [String] and slug: of the collection that is there
        # @return [Refused]
        def another(wanted, kind, name:, slug:)
          new(<<~WORDS)
            Nothing was taken over. The namespace #{wanted[:namespace]} is that of the collection "#{name}" (/c/#{slug}), which is not "#{wanted[:name]}" (/c/#{wanted[:slug]}) and has nothing of the kind #{kind}.
            If the documents from before are its documents, ask for it by its address (slug: "#{slug}"). If they are not, they are in another namespace: say that one.
          WORDS
        end

        # A source of another kind has the name
        #
        # @return [Refused]
        def named(name, kind, collection)
          new(<<~WORDS)
            Nothing was taken over. The collection "#{collection}" has a source "#{name}" that is not of the kind #{kind}, and two sources of a collection cannot have one name.
            Give that source another name, then do this again.
          WORDS
        end
      end
    end

    # A place that was read before. ref: what the listings and readings call it; overrides: its own settings, such as "limit"
    Source = Data.define(:ref, :name, :where, :every_hours, :overrides, :paused, :next_read_at) do
      def initialize(every_hours: 24, overrides: {}, paused: false, next_read_at: nil, **) = super
    end

    # A document as it was known. facets and details: plain JSON with String keys, as a source would have brought them;
    # memory: the number of the memory that HTM has of its text, nil when it never had one; stamp: as its source would
    # make it now; waiting: attempts:, error: and failed_at:, for one whose memory is not there, and nothing else
    Document = Data.define(:key, :title, :text, :address, :date, :facets, :details, :memory, :stamp, :created_at, :imported_at, :waiting) do
      def initialize(address: nil, date: nil, facets: {}, details: {}, memory: nil, stamp: nil, created_at: nil, imported_at: nil, waiting: {}, **) = super
    end

    # That a source listed a document. source: its ref; key: of the document; at: when
    Listed = Data.define(:source, :key, :at)

    # One reading of a source, as it ended. source: its ref
    Read = Data.define(:source, :trigger, :state, :found, :added, :left_over, :error, :finished_at, :created_at) do
      def initialize(found: 0, added: 0, left_over: 0, error: nil, finished_at: nil, **) = super
    end

    # What HTM has of a document's text. metadata: what it says beside it; terms: those it is tagged with, of the
    # vocabularies that were asked for, each "vocabulary", "code" and "name"
    Remembered = Data.define(:id, :metadata, :terms)

    # What was done.
    #
    # counts   - Hash of what was made anew: sources, documents, listings, readings
    # shared   - Array of [key of the document, memory, its new number] whose memory another document has too
    # missing  - Array of keys whose memory is gone: they wait to be imported again
    # repaired - Hash of what an earlier time had left otherwise: name of an enricher or "stamps" => how many documents
    Report = Data.define(:counts, :shared, :missing, :repaired)

    class << self
      # @return [Boolean] whether the memory's database has the tables of the documents
      def ready? = HTM.db.table_exists?(:htmseek_documents)

      # @return [String] the name of the database that is taken over into
      def into = HTM.db.get(Sequel.function(:current_database))

      # What the crew wrote before there were collections lay in the folder of the pages itself
      #
      # @param slug [String] of the collection whose they become
      # @param folder [String]
      # @return [Integer] how many were moved
      def move_pages(slug, folder: Crew::Pages::FOLDER)
        loose = Dir[File.join(folder, "*.json")]
        place = File.join(folder, slug)
        FileUtils.mkdir_p(place)
        FileUtils.mv(loose, place)
        loose.size
      end
    end

    # @param collection [Hash] slug:, name:, domain:, public:, namespace: where the memories are, answers_namespace:. The collection in
    #   that namespace is taken when it has the slug or the name, or something of the kind already; none there: it is made
    # @param kind [String] of the sources and documents: the name of your source
    # @param vocabularies [Array<String>] those whose terms a Remembered shall say
    # @param same_place [#call] where => what two places that are one have in common, as an address may be written in several ways
    # @param gifts [#call] (Document, Remembered or nil) => { name of an enricher => what it would have given, as plain JSON }:
    #   what was asked for later and is known to the memory only, so that it is not asked for again
    # @param apart [#call] ("facets" and "details" that a document's source is said to have brought) => [ what it
    #   did bring, { name of an enricher => what of it that one gave } ]: for documents of an earlier time that mixed them
    def initialize(collection:, kind:, vocabularies: [], same_place: ->(where) { where }, gifts: ->(_document, _memory) { {} }, apart: ->(own) { [ own, {} ] })
      @wanted       = collection
      @kind         = kind
      @vocabularies = vocabularies
      @same_place   = same_place
      @gifts        = gifts
      @apart        = apart
      @collection   = nil
    end

    # @param sources [Array<Source>]
    # @param documents [Array<Document>]
    # @param listings [Array<Listed>]
    # @param readings [Array<Read>]
    # @return [Report]
    # @raise [Refused] then nothing was done
    def call(sources: [], documents: [], listings: [], readings: [])
      HTM.db.transaction do
        HTM::NodeMerge.lock # before any document, as everywhere
        @collection = place
        mine        = adopt_sources(sources)
        known       = known_documents(documents)
        given       = fresh(documents, known.keys)
        counts      = { sources: mine.count(&:last), documents: given.size, listings: adopt_listings(mine, listings, documents), readings: adopt_readings(mine, readings) }
        repaired    = mend(documents, known)
        # The memories say of their documents what is known now that these are listed. That tells of the change, if there is any to write.
        # HTM's lock is held for all of it, as an adoption is all or nothing: nothing else runs during a move
        @collection.changed! if Memory::Settling.new(@collection).call.zero? && [ *counts.values, *repaired.values ].any?(&:positive?)
        Report.new(counts:, repaired:, shared: given.filter_map(&:shared), missing: given.filter_map(&:missing))
      end
    end

    private

    # The collection is known by its namespace, where the memories are. One that
    # was made by hand has another namespace: none of the memories would be
    # found, and all be read again. And the one in the namespace has to be the
    # one that was asked for, as two plugins may say the same namespace.
    #
    # @return [::Collection]
    # @raise [Refused]
    def place
      slug, name, namespace = @wanted.values_at(:slug, :name, :namespace)
      found = ::Collection.first(namespace:)
      return asked_for(found) if found

      other = ::Collection.where(slug:).or(Sequel.function(:lower, :name) => name.downcase).first
      raise Refused.by_hand(namespace, **other.values.slice(:name, :slug, :namespace)) if other

      ::Collection.create(**@wanted)
    end

    # It is the one asked for when it has the address or the name. Both may have
    # been changed since it was made: then it is known by what it has of this kind.
    #
    # @param found [::Collection] the one in the namespace
    # @return [::Collection] the same
    # @raise [Refused]
    def asked_for(found)
      return found if found.slug == @wanted[:slug] || found.name.casecmp?(@wanted[:name]) || of_this_kind?(found)

      raise Refused.another(@wanted, @kind, **found.values.slice(:name, :slug))
    end

    # @return [Boolean] whether a source or a document of the kind is in it
    def of_this_kind?(collection) = [ collection.sources_dataset, collection.documents_dataset ].any? { !it.where(kind: @kind).empty? }

    # A source is known by its place, as its name may have been changed since; or
    # by its name, when the place was. Those of another kind are not this plugin's
    #
    # @return [Array<Array(Object, ::Source, Boolean)>] the ref, its source, and whether that is new
    # @raise [Refused] a source of another kind has the name of one that would be made
    def adopt_sources(sources)
      by_name  = @collection.sources_dataset.where(kind: @kind).as_hash(:name)
      by_place = by_name.values.to_h { [ @same_place.call(it.where), it ] }
      others   = @collection.sources_dataset.exclude(kind: @kind).select_map(:name)
      sources.map do |given|
        source = by_place[@same_place.call(given.where)] || by_name[given.name]
        raise Refused.named(given.name, @kind, @collection.name) if source.nil? && others.include?(given.name)

        [ given.ref, source || ::Source.create(collection_id: @collection.id, kind: @kind, **given.to_h.except(:ref)), source.nil? ]
      end
    end

    # Those of the kind that no source has for itself: the same key may be another document of another kind
    #
    # @return [Sequel::Dataset]
    def own_documents = @collection.documents_dataset.where(kind: @kind, scope_source_id: nil)

    # @return [Hash{String => ::Document}] by key, those that are here already
    def known_documents(documents) = own_documents.where(key: documents.map(&:key)).as_hash(:key)

    # @param known [Array<String>] keys
    # @return [Array<One>] the documents that are new, stored
    def fresh(documents, known)
      fresh    = documents.reject { known.include?(it.key) }
      memories = memories_of(fresh)
      store(fresh.map { one(it, memories) })
    end

    # @param memories [Hash{Integer => Remembered}]
    # @return [One]
    def one(document, memories) = One.new(document, memories[document.memory], collection: @collection, kind: @kind, gifts: @gifts)

    # Each gets the number of its memory, unless another document has that
    #
    # @param adopted [Array<One>]
    # @return [Array<One>] the same
    def store(adopted)
      taken = ::Document.select_map(:id).to_set
      first, others = adopted.partition { (id = it.number) && taken.add?(id) }
      first.each { |one| one.store(id: one.number) }
      count_on
      others.each(&:store)
      first + others
    end

    # @return [Hash{Integer => Remembered}] the memories that are still there
    def memories_of(documents)
      nodes = HTM.db[:nodes].where(id: documents.filter_map(&:memory), namespace: @collection.namespace).select(:id, :metadata).as_hash(:id)
      terms = terms_of(nodes.keys)
      nodes.transform_values { Remembered.new(id: it[:id], metadata: it[:metadata].to_h, terms: terms.fetch(it[:id], [])) }
    end

    # @param node_ids [Array<Integer>] of the collection
    # @return [Hash{Integer => Array<Hash>}] the terms that they are tagged with
    def terms_of(node_ids)
      return {} if @vocabularies.empty?

      rows = @collection.within do
        HTM::Models::NodeTag.where(node_id: node_ids).join(:tags, id: :tag_id).join(:vocabulary_terms, id: :vocabulary_term_id)
                            .where(vocabulary: @vocabularies).order(:node_id, :external_id)
                            .select_map([ :node_id, :vocabulary, Sequel[:external_id].as(:code), Sequel[:label].as(:name) ])
      end
      rows.each_with_object({}) { |(id, vocabulary, code, name), found| (found[id] ||= []) << { "vocabulary" => vocabulary, "code" => code, "name" => name } }
    end

    # The next new number is above all that were given so far
    def count_on
      HTM.db.get(Sequel.lit("setval('htmseek_documents_id_seq', greatest((SELECT max(id) FROM htmseek_documents), nextval('htmseek_documents_id_seq')))"))
    end

    # @param mine [Array] see adopt_sources
    # @return [Integer] how many are new
    def adopt_listings(mine, listings, documents)
      ids    = own_documents.select_hash(:key, :id)
      stamps = documents.to_h { [ it.key, it.stamp ] }
      ours   = mine.to_h { |ref, source, _| [ ref, source.id ] }
      rows   = listings.map { { source_id: ours.fetch(it.source), document_id: ids.fetch(it.key), stamp: stamps.fetch(it.key), last_seen_at: it.at, created_at: it.at } }
      insert_new(::Listing, rows, %i[source_id document_id])
    end

    # @return [Integer] how many are new
    def adopt_readings(mine, readings)
      ours = mine.to_h { |ref, source, _| [ ref, source ] }
      rows = readings.map { { **it.to_h.except(:source), source_id: ours.fetch(it.source).id } }
      made = insert_new(::Reading, rows, %i[source_id created_at])
      ours.each_value { |source| source.update(last_read_at: source.readings_dataset.max(:finished_at)) } if made.positive?
      made
    end

    # @param unique [Array<Symbol>] the columns that say which row it is
    # @return [Integer] how many were not there
    def insert_new(model, rows, unique)
      known = model.where(source_id: rows.map { it[:source_id] }.uniq).select_map(unique).to_set
      fresh = rows.reject { known.include?(it.values_at(*unique)) }
      model.multi_insert(fresh)
      fresh.size
    end

    # @param known [Hash{String => ::Document}]
    # @return [Hash{String => Integer}] see Report
    def mend(documents, known)
      old      = documents.to_h { [ it.key, it ] }.slice(*known.keys)
      memories = memories_of(old.values)
      pairs    = old.to_h { |key, document| [ known[key], one(document, memories) ] }
      @collection.within do
        Memory::Relations.known(HTM::Models::Node.exclude(embedding: nil).select(:id)) # they were looked for right after the embedding
        Mending.all(pairs, apart: @apart)
      end
    end
  end
end

require_relative "adopting/one"
require_relative "adopting/mending"
require_relative "adopting/old_file"
