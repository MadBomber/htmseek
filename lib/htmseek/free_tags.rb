# frozen_string_literal: true

require_relative "tag_path"

module Htmseek
  # The tags that come with the documents, of vocabularies to which anybody may add a term
  # (Vocabulary#open). Nobody lists them, so they are known by what they begin with: whatever
  # is within the prefix of such a vocabulary is a document's, and nothing else may be there.
  module FreeTags
    # A tag as a document is given it. names: what is written at each level below the prefix
    Filed = Data.define(:path, :names)

    SHOWN = 80 # characters of a tag in a note

    module_function

    # Only a collection that has such a vocabulary, by its domain or one of its sources, keeps its prefix for the
    # documents: in any other the models may write there, as before the plugin was installed.
    #
    # @return [Array<Vocabulary>] the open ones of the collection whose memory is asked now; none outside of any
    def vocabularies(home = HTM::Namespace.home) = Here.vocabularies(home)

    # What HTM keeps from its models and robots (its setting reserved_tag_prefixes)
    #
    # @param home [String] a namespace
    # @return [Array<String>] what the documents' tags begin with there
    def reserved(home) = vocabularies(home).map(&:prefix)

    # @param ground [Hash] domain: and kinds: of a collection
    # @return [Array<Vocabulary>] the open ones there
    def open(**ground) = Htmseek.registry.vocabularies_for(**ground).select(&:open)

    # Which collection is asked, for as long as a block within it runs: so its record is at hand, which asks about its sources once
    module Here
      KEY = :htmseek_free_tags

      # home - the namespace; collection - nil when the namespace is of none
      Held = Struct.new(:home, :collection) do
        # @return [Array<Vocabulary>]
        def vocabularies = collection&.open_vocabularies || []
      end

      module_function

      # @param collection [::Collection]
      # @return [Object] of the block
      def within(collection)
        before = Fiber[KEY]
        home   = collection.namespace
        Fiber[KEY] = Held.new(home, collection) unless before&.home == home
        yield
      ensure
        Fiber[KEY] = before
      end

      # @return [Array<Vocabulary>]
      def vocabularies(home = HTM::Namespace.home)
        held = Fiber[KEY]
        (held&.home == home ? held : Held.new(home, ::Collection.first(namespace: home))).vocabularies
      end
    end

    # @param name [String, nil] of any vocabulary
    # @return [Vocabulary, nil] nil also for one that is not open
    def vocabulary(name) = vocabularies.find { it.name == name }

    # @param path [String] of a tag
    # @return [Vocabulary, nil] the one it is of
    def owner(path) = vocabularies.find { TagPath.within?(path, it.prefix) }

    # @param paths [Array<String>] of tags
    # @return [Array<String>] without these
    def without(paths)
      prefixes = vocabularies.map(&:prefix)
      paths.reject { |path| prefixes.any? { TagPath.within?(path, it) } }
    end

    # @param path [String] of a tag
    # @return [Boolean] whether it is one of these, or has any of them below it
    def touch?(path) = vocabularies.map(&:prefix).any? { TagPath.within?(path, it) || TagPath.below?(it, path) }

    # @param terms [Array<Hash>] "vocabulary" and "code", the tag as it is written in the document, of each
    # @return [Array<Filed>] those of open vocabularies, each tag once
    def filed(terms)
      prefixes = vocabularies.to_h { [ it.name, it.prefix ] }
      terms.filter_map do |term|
        prefix = prefixes[term["vocabulary"]] or next
        paths, names = TagPath.folded(term["code"]).transpose
        Filed.new(path: [ prefix, *paths ].join(":"), names: names.map { it.first(TagPath::LONGEST) }) if paths
      end.uniq(&:path)
    end

    # What cannot be read out of the path that a term is filed under
    #
    # @param terms [Array<Term>]
    # @return [Array<String>] a sentence each
    def notes(terms)
      terms.select { vocabulary(it.vocabulary) }.map(&:code).uniq.filter_map do |code|
        path = TagPath.fold(code)
        next "A tag was left out: nothing is written there." unless path

        %(The tag "#{TagPath.readable(code).truncate(SHOWN)}" is long. It is filed as "#{path.truncate(SHOWN)}".) if TagPath.cut?(code)
      end.uniq
    end

    # An open vocabulary whose prefix begins like the terms of a list that HTM has: the terms would be taken for free tags,
    # or stand among them. Lists with a prefix of their own were compared when the plugins were loaded (Registry::Check).
    #
    # @param open [Array<Vocabulary>] those that a collection has or would have
    # @return [Array<String>] a sentence each
    def taken(open = vocabularies)
      prefixed = Htmseek.registry.vocabularies.select(&:prefix).map(&:name)
      open.filter_map do |own|
        prefix = own.prefix
        root   = TagPath.levels(prefix).first
        list   = HTM.db[:vocabulary_terms].where(Sequel.|({ path: root }, Sequel.like(:path, "#{root}:%"))).exclude(vocabulary: prefixed).get(:vocabulary)
        "The tags of #{own.title} would begin with #{prefix.inspect}, as terms of the list #{list.inspect} do. One of the two plugins has to be removed." if list
      end
    end

    # @param column [Object] with the names of tags, as Sequel has it
    # @return [Object] SQL that is true for these tags; false when no vocabulary is open
    def among(column) = vocabularies.map { |own| own.prefix.then { Sequel.|({ column => it }, Sequel.like(column, "#{it}:%")) } }.reduce(:|) || Sequel.lit("false")

    # What a tag says of itself, for whoever shows it
    #
    # @param rows [Array<Hash>] of tags of a collection: name: and vocabulary:
    # @param home [String] the namespace of the collection
    # @return [Array<Hash>] these have the name of their vocabulary too, and names: what is written at each level
    def named(rows, home: HTM::Namespace.home)
      names = Names.of(rows.pluck(:name), home:)
      rows.map { told(it, names) }
    end

    # @param row [Hash] of a tag
    # @param names [Hash{String => Array<String>}] what is written at the levels of those that come with the documents
    # @return [Hash] the row, with its vocabulary and names: if it is one of them
    def told(row, names)
      name    = row[:name]
      written = names[name]
      written ? { **row, vocabulary: owner(name).name, names: written } : row
    end

    # What is written at the levels of these tags. Two documents may write a tag in two ways; it is the way of the first then.
    module Names
      # That of a document which has the tag, or else of one that has a tag below it
      SQL = <<~SQL
        SELECT asked.path, own.names FROM unnest(:paths) AS asked(path)
        LEFT JOIN LATERAL (
          (SELECT names FROM htmseek_filings filed WHERE filed.collection_id = :collection AND filed.path = asked.path ORDER BY document_id LIMIT 1)
          UNION ALL
          (SELECT names FROM htmseek_filings filed WHERE filed.collection_id = :collection AND filed.path > asked.path || ':' AND filed.path < asked.path || ';'
           ORDER BY path, document_id LIMIT 1)
          LIMIT 1) own ON true
      SQL

      module_function

      # @param paths [Array<String>] of any tags
      # @param home [String] the namespace of the collection
      # @return [Hash{String => Array<String>}] each that comes with the documents => the names of all its levels
      def of(paths, home: HTM::Namespace.home)
        free = paths.uniq - FreeTags.without(paths)
        return {} if free.empty?

        db = HTM.db
        db.fetch(SQL, paths: Sequel.pg_array(free, :text), collection: db[:htmseek_collections].where(namespace: home).get(:id)).to_h { written(it) }
      end

      # @param row [Hash] path: and names: of a filing, maybe of a tag below this one
      # @return [Array] the path, and the names of all its levels
      def written(row)
        path = row[:path]
        [ path, levels(path, row[:names].to_a) ]
      end

      # @param path [String]
      # @param names [Array<String>] of the levels below the prefix, maybe of a tag below this one; none: nobody wrote it
      # @return [Array<String>]
      def levels(path, names)
        words = TagPath.in_words(path)
        above = TagPath.depth(FreeTags.owner(path).prefix)
        words.each_with_index.map { |word, at| (names[at - above] if at >= above) || word }
      end

      # @param paths [Array<String>]
      # @return [Hash{String => String}] each that comes with the documents => what is written at its last level
      def last(paths) = of(paths).transform_values(&:last)
    end
  end
end
