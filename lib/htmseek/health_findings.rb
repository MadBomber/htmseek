# frozen_string_literal: true

module Htmseek
  module Health
    # One method for each finding. All take the numbers (see Numbers#read) and
    # give a Finding, or nil when there is nothing to say.
    module Findings
      KINDS = %i[noise loose identifiers homemade coverage embeddings index epistemics times spelled].freeze

      module_function

      # ── noise ──

      def noise(numbers)
        scanned, noise, secrets = numbers[:hygiene].values_at(:scanned, :noise, :secrets)
        found = noise + secrets
        return no_noise(scanned) if found.zero?

        Finding.new(id: "noise", level: "act", title: "#{plural(found, "memory", "memories")} should not be here",
                    meaning: "HTM's hygiene audit found #{noise} that look like noise and #{secrets} that hold a password or a key.",
                    advice: "Read them, change any secret that leaked, then run hygiene_clean. It only marks them as deleted.")
      end

      def no_noise(scanned)
        Finding.new(id: "noise", level: "good", title: "No noise and no secrets",
                    meaning: "HTM's hygiene audit read #{plural(scanned, "memory", "memories")} and would have kept every one of them.")
      end

      # ── what no document holds ──

      def loose(numbers)
        count = numbers[:loose].to_i
        return if count.zero?

        Finding.new(id: "loose", level: "know", title: "#{plural(count, "memory belongs", "memories belong")} to no document",
                    meaning: "Something else than HTMseek wrote them into this collection's namespace, as the htm command does. No search here finds them, and the numbers of articles and propositions leave them out.",
                    advice: "To find them, attach a source of the kind Memories of HTM to another collection, and give it the namespace of this one.")
      end

      # ── identifiers ──

      def identifiers(numbers)
        counts, stored = numbers.values_at(:identifiers, :authorities)
        could, known, records = counts.values_at(:could, :known, :records)
        return if records.zero?

        lists = authorities(stored)
        could.zero? ? all_identified(known, lists) : unidentified(counts, lists)
      end

      # @param stored [Hash{String => Integer}] records of each authority, by its title
      # @return [String] such as "Plants of Europe (12 records), Pests (1 record)"
      def authorities(stored)
        stored.map { |title, count| "#{title} (#{plural(count, "record")})" }.join(", ")
      end

      def all_identified(known, lists)
        Finding.new(id: "identifiers", level: "good", title: "#{plural(known, "entity has", "entities have")} an official identifier",
                    meaning: "Looked up in #{lists}. No other name can be matched without doubt.")
      end

      def unidentified(counts, lists)
        entities, known, could = counts.values_at(:entities, :known, :could)
        linked = known.zero? ? "No entity is linked to them yet" : "Only #{plural(known, "entity is", "entities are")} linked"
        Finding.new(id: "identifiers", level: "act", title: "#{plural(could, "entity", "entities")} could have an official identifier",
                    meaning: "Published lists are stored: #{lists}. #{linked}, " \
                             "although #{could} of #{entities} names mean exactly one record. With an identifier, two names for one thing are never taken for two things.",
                    advice: "The entities were found before the lists were stored. Extract them again, or teach each one its record (HTM::AuthorityMatch).",
                    figure: { part: could, whole: entities })
      end

      # ── tags the model made, beside those of a vocabulary ──

      def homemade(numbers)
        counts = numbers[:vocabulary]
        title, own, same, filed, terms = counts.values_at(:title, :own, :same, :filed, :terms)
        return if terms.zero?

        origin = "#{plural(filed, "tag comes", "tags come")} from #{title}, #{share(filed, terms)} of its #{commas(terms)} terms. The model made up #{commas(own)} more"
        same.positive? ? repeated_tags(counts, origin) : separate_tags(origin)
      end

      def separate_tags(origin)
        Finding.new(id: "homemade", level: "know", title: "Two sets of tags live side by side", meaning: "#{origin}.")
      end

      # @param counts [Hash] see Numbers#vocabulary
      def repeated_tags(counts, origin)
        title, own, same = counts.values_at(:title, :own, :same)
        Finding.new(id: "homemade", level: "act", title: "#{plural(same, "home-made tag repeats", "home-made tags repeat")} a #{title} term",
                    meaning: "#{origin}, and #{same} of these end in a word that #{title} has a term for.",
                    advice: "The tag curator does not see these pairs: it compares whole paths, and #{title} files its terms under other parents. Merge them by hand, or let HTM compare the last word too.",
                    figure: { part: same, whole: own })
      end

      # ── propositions without an entity ──

      def coverage(numbers)
        have, all = numbers[:coverage].find { it[:id] == "entities" }&.fetch(:propositions)&.values_at(:have, :of)
        nameless(all - have, all) if all && have < all
      end

      def nameless(without, all)
        Finding.new(id: "coverage", level: "know", title: "#{plural(without, "proposition names", "propositions name")} no entity",
                    meaning: "That is #{share(without, all)} of them. Search finds these by words, tags and meaning. They are counted under no name, and " \
                             "the caretakers cannot tell what they are about.",
                    advice: "Many say how something was done and name nothing, which is fine. If one you know is missing its entity, extract that article again.",
                    figure: { part: without, whole: all })
      end

      # ── vectors ──

      def embeddings(numbers)
        with, stale, profiles = numbers[:embeddings].values_at(:with, :stale, :profiles)
        profile, *others = profiles
        profile && others.empty? && stale.zero? ? one_way(with, profile) : several_ways(stale, profiles.size)
      end

      def one_way(with, profile)
        prefix = profile[:prefix].to_s.strip
        Finding.new(id: "embeddings", level: "good", title: "All vectors can be compared with each other",
                    meaning: "One model, #{profile[:model]}, made all #{commas(with)}#{", each with the prefix “#{prefix}”" unless prefix.empty?}.")
      end

      def several_ways(stale, ways)
        Finding.new(id: "embeddings", level: "act", title: "#{plural(stale, "vector was", "vectors were")} made another way",
                    meaning: "#{plural(ways, "model or prefix is", "models or prefixes are")} in use. Distances between vectors of different models mean nothing.",
                    advice: "Run: htm db rebuild_embeddings")
      end

      # @param numbers [Hash] index: see Memory::VectorIndex.fault
      def index(numbers)
        case numbers[:index]
        when :torn    then torn
        when :crowded then crowded
        end
      end

      def torn
        Finding.new(id: "index", level: "act", title: "The index of the vectors is damaged",
                    meaning: "It finds fewer memories than there are, in every collection. What is alike is then compared without it, which takes longer, and some lists of similar documents may stay empty.",
                    advice: "In the memory's database, run: VACUUM nodes. If this stays, run: REINDEX INDEX CONCURRENTLY idx_nodes_embedding.")
      end

      def crowded
        Finding.new(id: "index", level: "know", title: "Another collection stands before this one in the index of the vectors",
                    meaning: "All collections share one index, and memories of another one are nearer to these than their own neighbours. Nothing is damaged. " \
                             "What is alike here is compared without the index, which is right and takes longer.")
      end

      # ── how HTM came to know it ──

      def epistemics(numbers)
        by = numbers[:epistemics]
        concluded = by.except("asserted", "extracted").values.sum
        title, ending = conclusions(concluded)
        Finding.new(id: "epistemics", level: "good", title:,
                    meaning: "#{plural(by["asserted"].to_i, "memory was", "memories were")} stated: the articles. #{origins(by["extracted"].to_i, numbers[:rooted])} #{ending}")
      end

      # @param count [Integer] memories that are neither stated nor extracted
      # @return [Array(String, String)] the finding's title and its last sentence
      def conclusions(count)
        return [ "Everything here was read, nothing was concluded", "So nothing needs a confidence." ] if count.zero?

        [ "#{plural(count, "memory is", "memories are")} a conclusion", "The rest carry how sure the robot was." ]
      end

      def origins(extracted, rooted)
        lost = extracted - rooted
        "#{plural(extracted, "was", "were")} extracted from them, #{lost.zero? ? "and every one leads back to its article" : "but #{lost} no longer lead back to an article"}."
      end

      # ── dates, and merged names ──

      def times(numbers)
        read, derived = numbers[:times].values_at("inferred", "derived").map(&:to_i)
        return if read.zero?

        example = numbers[:dated]&.then { ", such as #{it}" }
        Finding.new(id: "times", level: "know", title: "#{plural(read, "proposition got its", "propositions got their")} own date",
                    meaning: "#{commas(derived)} propositions have the date of their article. In #{read} HTM read another date from the words themselves#{example}.",
                    advice: "Questions about a period use these dates, so an article from 2021 can turn up under 2018.")
      end

      def spelled(numbers)
        merged = numbers[:merged]
        return if merged.zero?

        Finding.new(id: "spelled", level: "good", title: "#{plural(merged, "entity stands", "entities stand")} for another name",
                    meaning: "They were merged when two names turned out to be one thing. Both names still find it, and a merge can be taken apart.")
      end

      # ── words ──

      def plural(...)    = Caretakers::Words.plural(...)
      def commas(number) = Caretakers::Words.commas(number)

      # @return [String] in percent; never 100% for less than all
      def share(part, whole)
        percent = 100.0 * part / whole
        return "#{percent.round(1)}%" if percent < 10

        "#{part < whole ? [ percent.round, 99 ].min : 100}%"
      end
    end
  end
end
