# frozen_string_literal: true

module Htmseek
  class Registry
    # What the texts of a collection are from, and what one is called
    Origin = Value.define(corpus: nil, text: "document")

    # A kind of collection, and what of all that is installed is for it
    #
    # domain   - the name of its domain
    # kinds    - Array of the kinds of its sources
    # registry - Registry
    Ground = Data.define(:domain, :kinds, :registry) do
      # @return [Array<Array(Class, String)>] each enricher that runs there, and why
      def enrichers
        registry.enrichers.map { [ it, reason(it.about) ] }.select(&:last)
      end

      # @return [Array<Facet>] each key once
      def facets = serving.flat_map(&:facets).group_by(&:key).values.map { one_of(it) }

      # Of plugins that declare the same key: a source's list of names, and a plugin that knows who is who. The chosen
      # one keeps its own narrow: beside the results stored values are counted, and where a value stands for several,
      # choosing it would find more than its line says
      #
      # @param same [Array<Facet>]
      # @return [Facet] the one that knows what a value stands for, or the first
      def one_of(same) = same.find { it.means || it.ids } || same.first

      # @return [Array<Vocabulary>] the domain's first, each name once
      def vocabularies
        [ *registry.domain(domain)&.vocabularies, *serving.flat_map(&:vocabularies) ].uniq(&:name)
      end

      # @return [Origin] what its sources say in common about their texts; neutral where they differ, or one is gone
      def origin
        said = kinds.map { registry.source(it)&.about.to_h.values_at(:corpus, :text) }
        corpus, text = [ said.map(&:first), said.map(&:last) ].map { |words| words.first if words.uniq.one? { true } }
        Origin.new(corpus:, **{ text: }.compact)
      end

      # @param slot [Symbol]
      # @return [Array<View>] in their order
      def views(slot)
        registry.plugins.flat_map(&:views).select { it.suits?(domain, kinds) }.group_by(&:slot).fetch(slot, []).sort_by { [ it.order, it.id ] }
      end

      # @param info [EnricherInfo]
      # @return [String, nil] why it runs here, a sentence; nil when it does not
      def reason(info)
        needs = [ domain_reason(info.needs_domain), kind_reason(info.kinds), extension_reason(info.needs_extension) ]
        return if needs.include?(false)

        met = needs.compact
        met.empty? ? "it runs in every collection" : met.join(" and ")
      end

      # Each of these: nil when nothing is needed, false when the need is not met

      def domain_reason(needed) = needed && (needed == domain && "this collection's domain is #{needed}")

      def kind_reason(needed)
        return unless needed

        kind = (needed & kinds).first
        kind ? "it has #{source_title(kind)} source" : false
      end

      def extension_reason(needed) = needed && (registry.extension?(needed) && "the #{needed} extension is installed")

      # @param kind [String]
      # @return [String] "a PubMed"; the kind itself when its plugin is gone
      def source_title(kind)
        title = registry.source(kind)&.about&.title || kind
        "#{title.match?(/\A[aeio]/i) ? "an" : "a"} #{title}"
      end

      # @return [Array<Plugin>] those whose facets and vocabularies are for its documents
      def serving = registry.plugins.select { it.serves?(kinds) }
    end
  end
end
