# frozen_string_literal: true

require_relative "health_coverage"

module Htmseek
  module Health
    # What happened to the memory: when it was filled, what was asked of it,
    # and what comes back. Reads only.
    module Life
      # Pauses longer than this are cut out of the timeline
      PAUSE = 45 * 60
      BIN   = 5 * 60

      # Kinds in the order the page draws them, and where their times are
      LANES = {
        # When the first piece of each was stored
        article: [ "Articles", "SELECT min(n.created_at) AS at FROM #{TEXTS} AND n.namespace = :home AND n.epistemic_status = 'asserted' GROUP BY #{DOCUMENT}" ],
        proposition: [ "Propositions", "SELECT n.created_at AS at FROM #{TEXTS} AND n.namespace = :home AND n.epistemic_status = 'extracted'" ],
        entity: [ "Entities", "SELECT created_at AS at FROM entities WHERE namespace = :home" ],
        tag: [ "Tags", "SELECT created_at AS at FROM tags WHERE namespace = :home AND vocabulary_term_id IS NULL AND NOT :free" ],
        given: [ "Tags in the documents", "SELECT created_at AS at FROM tags WHERE namespace = :home AND :free" ],
        filed: [ "%s terms", "SELECT created_at AS at FROM tags WHERE namespace = :home AND vocabulary_term_id IS NOT NULL" ],
        note: [ "Robot notes", "SELECT created_at AS at FROM nodes WHERE namespace = :own" ],
        recall: [ "Recalls", "SELECT created_at AS at FROM recall_logs WHERE namespace = :home" ]
      }.freeze

      # How often memories were asked for, in groups
      HEAT = { "never" => 0..0, "once" => 1..1, "two or more times" => 2.. }.freeze

      module_function

      # @param own [String] the namespace of the robots' notes
      # @param title [String] of the vocabularies, see Lists#title
      # @return [Hash] stretches: [{ from:, until: }], lanes: [{ kind:, name:, total:, bins: [{ at:, count: }] }]
      def timeline(own, db = HTM.db, title: "Vocabulary")
        lanes = LANES.map do |kind, (name, sql)|
          rows = db.fetch("SELECT floor(extract(epoch FROM at) / #{BIN})::bigint * #{BIN} AS at, count(*) AS count FROM (#{sql}) t GROUP BY 1 ORDER BY 1",
                          home: HTM::Namespace.home, own:, free: FreeTags.among(:name)).all
          { kind: kind.to_s, name: format(name, title), total: rows.sum { it[:count] }, bins: rows.map { it.slice(:at, :count) } }
        end
        lanes.reject! { it[:total].zero? }
        { bin: BIN, stretches: stretches(lanes.flat_map { |lane| lane[:bins].map { it[:at] } }), lanes: }
      end

      # The times something happened, without the pauses
      #
      # @param times [Array<Integer>] starts of bins, in seconds
      # @return [Array<Hash>] { from:, until: }
      def stretches(times, pause: PAUSE, bin: BIN)
        times.uniq.sort.slice_when { |before, after| after - before > pause }.map { { from: it.first, until: it.last + bin } }
      end

      # The recall log
      #
      # @param dataset [Dataset]
      # @return [Hash] recalls: newest first, returned: the memories that came back most, total:
      def recalls(dataset, limit: 40)
        recent = HTM::RecallLog.recent(limit: 1000)
        { total: recent.size, recalls: recent.first(limit).map { recall(it, dataset) },
          strategies: tally(recent, :strategy), robots: tally(recent, :robot), returned: returned(recent, dataset) }
      end

      def tally(entries, field) = entries.map { it[field] }.tally

      # @return [Array<Hash>] the memories that came back in the most recalls
      def returned(entries, dataset)
        counts = entries.flat_map { it[:node_ids].uniq }.tally
        counts.max_by(8) { |id, count| [ count, -id ] }.filter_map { |id, count| memory(dataset, id)&.merge(count:) }
      end

      def recall(entry, dataset)
        found = entry[:node_ids].filter_map { memory(dataset, it) }
        { id: entry[:id], query: entry[:query], strategy: entry[:strategy], robot: entry[:robot], at: entry[:created_at].iso8601, count: entry[:result_count],
          found: found.first(3), articles: found.map { it[:article_id] }.uniq }
      end

      # @return [Hash, nil] nil for a memory the page does not know, such as a note
      def memory(dataset, id)
        article = dataset.article_of(id) or return
        own     = dataset.proposition(id)
        article_id, title = article.to_h.values_at(:id, :title)
        { **(own ? { kind: "proposition", id:, name: own.text } : { kind: "article", id: article_id, name: title }), article_id: }
      end

      # How often memories were asked for
      #
      # @return [Hash] groups: [{ name:, count: }], most: [Hash], coldest_at:
      def heat(dataset, db = HTM.db)
        nodes  = db[:nodes].where(deleted_at: nil, namespace: HTM::Namespace.home)
        counts = nodes.group_and_count(:access_count).to_hash(:access_count, :count)
        most   = nodes.where { access_count > 0 }.reverse(:access_count, :last_accessed).limit(8).select_map(%i[id access_count last_accessed])
        { groups: HEAT.map { |name, times| { name:, count: asked_for(counts, times) } },
          most: most.filter_map { |id, count, at| memory(dataset, id)&.merge(count:, at: at.iso8601) },
          cold_after_days: HTM::Robots.settings.dig(:archivist, :cold_after_days).to_i }
      end

      # @param counts [Hash{Integer => Integer}] number of memories by how often they were asked for
      # @param times [Range]
      # @return [Integer] memories asked for that often
      def asked_for(counts, times) = counts.select { |often, _memories| times.cover?(often) }.values.sum
    end
  end
end
