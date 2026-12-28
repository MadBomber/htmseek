# frozen_string_literal: true

module Htmseek
  class Search
    # A request that cannot be searched for. Its message is for the page.
    class Refused < StandardError; end

    # What the page asked for, checked
    Request = Data.define(:query, :scope, :limit, :timeframe, :now, :entity, :entity_type, :branch, :prefer, :status, :min_confidence, :rerank)

    # Its options for HTM, and how it is made from the request's JSON
    class Request
      SCOPES  = %w[everything articles propositions].freeze
      LIMITS  = (3..30)
      LONGEST = 1000
      # Taken as they are. Those before the last must be text.
      FILTERS = %w[timeframe now entity entity_type branch status min_confidence].freeze
      RERANK  = { "on" => true, "off" => false }.freeze

      class << self
        # @param given [Hash{String => Object}] the request's JSON
        # @return [Request]
        # @raise [Refused]
        def from(given)
          text  = tidy(given)
          query = text["q"].to_s
          check!(text, query)
          new(query:, scope: SCOPES.find { it == text["scope"] } || SCOPES.first, limit: limit(text["limit"] || Settings.get("core", "search_results")),
              prefer: text["branch_mode"] == "prefer", rerank: RERANK[text["rerank"]], **FILTERS.to_h { [ it.to_sym, text[it] ] })
        end

        # @return [Hash{String => Object}] without the fields that say nothing
        def tidy(given) = given.transform_values { it.is_a?(String) ? it.strip : it }.reject { |_, value| value.nil? || value == "" }

        # @return [Integer] the least for what is no number
        def limit(wanted) = Integer(wanted, exception: false).to_i.clamp(LIMITS)

        # @raise [Refused]
        def check!(text, query)
          odd = FILTERS[0...-1].find { text.key?(it) && !text[it].is_a?(String) }
          raise Refused, "\"#{odd}\" is not text." if odd
          raise Refused, "Type what to look for." if query.empty?
          raise Refused, "That is too long to search for. Shorten it to 1,000 characters." if query.size > LONGEST
        end
      end

      # @param strategy [Symbol]
      # @param data [Dataset] knows the entity a name stands for
      # @return [Hash] options for HTM#recall, without those that say nothing
      def options(strategy, data)
        {
          strategy:, limit: narrow? || data.pieces? ? WIDE : limit, timeframe: timeframe == "auto" ? :auto : timeframe, now:,
          entity: entity && (Search.entity_named(entity, data)&.id || entity), entity_type:, min_confidence:,
          **scoped, **preferring, rerank: (rerank if strategy == :hybrid && !preferring?)
        }.compact
      end

      # @return [Boolean] whether only one branch's memories are kept
      def narrow? = !branch.nil? && !prefer
      def preferring? = !branch.nil? && prefer

      # @param kind [String] what a memory that was found is
      # @return [Boolean]
      def wanted?(kind) = scope != "articles" || kind == "article"

      private

      # HTM extracted the propositions, and nobody but a source states anything here.
      # What else may be stated is left out of the answers, see #wanted?
      def scoped
        case scope
        when "articles"     then { status: status || "asserted" }
        when "propositions" then { status: "extracted" }
        else { status: }
        end
      end

      # query_tags count only where relevance is scored
      def preferring = preferring? ? { with_relevance: true, query_tags: [ branch ] } : {}
    end
  end
end
