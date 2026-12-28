# frozen_string_literal: true

module Htmseek
  module Caretakers
    # What a decision may touch: the things of its case and nothing else.
    # HTM checks that for entities and profiles, but takes any memory and any
    # tag a robot names. Checked when the robot decides, so that it hears it
    # and can choose again, and once more before the decision is applied.
    module Bounds
      # The memories each action keeps, and those it retires, out of its arguments
      MEMORIES = {
        merge_nodes:     ->(given) { [ [ given[:keep_id]&.to_i ].compact, HTM::Robots::Tools.ids(given[:drop_ids]) ] },
        supersede_node:  ->(given) { [ [ given[:current_id]&.to_i ].compact, [ given[:stale_id].to_i ] ] },
        record_conflict: ->(given) { [ HTM::Robots::Tools.ids(given[:node_ids]), [] ] },
        archive_nodes:   ->(given) { [ [], HTM::Robots::Tools.ids(given[:node_ids]) ] }
      }.freeze

      module_function

      # @param kind [Kinds::Kind] the case
      # @param action [Symbol]
      # @param arguments [Hash] what the robot called the tool with
      # @return [nil]
      # @raise [ArgumentError] when it goes beyond the case, or would hide an article's propositions
      def check!(kind, action, arguments)
        case action
        when :merge_tags     then check_tags!(kind.ends, arguments.values_at(:from, :into))
        when *MEMORIES.keys then check_memories!(kind.nodes, *MEMORIES.fetch(action).call(arguments))
        end
      end

      # @param own [Array<String>] the tags of the case
      # @raise [ArgumentError] also when one came with the documents: they would bring it back
      def check_tags!(own, named)
        within!("tag", own, named)
        given = named.compact.select { FreeTags.touch?(it) }
        raise ArgumentError, "tag #{given.join(", ")} comes with the documents and must stay as it is; pass" if given.any?
      end

      # @param own [Array<Integer>] the memories of the case
      # @raise [ArgumentError]
      def check_memories!(own, kept, retired)
        within!("memory", own, kept + retired)
        keep_sources!(retired)
      end

      # Memories that propositions were taken from. HTMseek shows a
      # proposition under its article, so with the article it would be gone too.
      #
      # @param ids [Array<Integer>]
      # @return [Set<Integer>]
      def sources(ids)
        return Set.new if ids.empty?

        nodes = Sequel[:nodes]
        HTM.db[:node_links].join(:nodes, id: :from_node_id)
           .where(kind: "derived_from", to_node_id: ids, nodes[:deleted_at] => nil, nodes[:epistemic_status] => "extracted")
           .distinct.select_map(:to_node_id).to_set
      end

      def within!(kind, own, named)
        strangers = named - own
        return if strangers.empty?

        raise ArgumentError, "#{kind} #{strangers.join(', ')} is not part of this case; act only on #{own.join(' and ')}"
      end

      def keep_sources!(retired)
        found = sources(retired)
        return if found.empty?

        raise ArgumentError, "memory #{found.to_a.join(', ')} is the source of other memories and must stay; keep it, or pass"
      end
    end
  end
end
