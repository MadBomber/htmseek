# frozen_string_literal: true

require "forwardable"
require_relative "reader"
require_relative "search/choices"
require_relative "search/request"
require_relative "search/row"

module Htmseek
  # One question asked of HTM three ways, with the reason for each place in
  # the answers. The page draws the three side by side.
  class Search
    extend SingleForwardable

    def_delegators "Htmseek::Search::Choices", :choices, :branches, :named

    # The quick ones first: hybrid search has a model read the question for tags
    STRATEGIES = %i[fulltext vector hybrid].freeze
    # recall has no filter for tags, and finds each piece of a text. To keep one
    # branch, or one piece of each, this many are asked for and the others left out.
    WIDE       = 100
    # Who asks. Hybrid search has an instance of its own, so that one still waiting for the tag model
    # does not hold up the quick searches of the next question.
    ROBOTS     = Hash.new("Atlas Search").merge(hybrid: "Atlas Hybrid Search").freeze

    # @param name [String] an entity's name or alias, in any case
    # @return [Dataset::Entity, nil] of several, the one in the most articles
    def self.entity_named(name, data)
      wanted = name.downcase
      data.entities.select { |entity| [ entity.name, *entity.aliases ].any? { it.downcase == wanted } }.max_by { it.article_ids.size }
    end

    # @param given [Hash{String => Object}] see Request.from
    # @param data [Dataset]
    # @param memory [#call] gets a strategy, yields the HTM to ask
    # @raise [Refused] also for a time, a status or a type HTM does not know
    def initialize(given, data, memory: Search.method(:memory))
      @request = Request.from(given)
      @data    = data
      @memory  = memory
      STRATEGIES.each { build(it) }
    end

    # What will be asked, before it is
    #
    # @return [Hash] searched: the question without its time phrase; from:, to: the time HTM read;
    def plan
      timeframe, searched = build(:fulltext).search_scope
      spans = [ timeframe ].flatten.compact
      query = @request.query
      {
        query:, searched:, from: spans.map(&:begin).compact.min&.iso8601, to: spans.map(&:end).compact.max&.iso8601,
        limit: @request.limit, relevance: @request.preferring?, narrowed: @request.narrow?, unknown_entity:, call: call_text
      }
    end

    # Asks HTM one way
    #
    # @param strategy [Symbol] one of STRATEGIES
    # @return [Hash] strategy:, ms:, found: the rows as the page needs them, or error:
    def column(strategy)
      @memory.call(strategy) do |htm|
        started = clock
        rows    = htm.recall(@request.query, explain: true, raw: true, **@request.options(strategy, @data))
        { strategy:, ms: elapsed(started), found: present(rows) }
      end
    rescue StandardError => e
      HTM.logger.warn "HTMseek: #{strategy} search: #{e.class}: #{e.message}"
      { strategy:, ms: nil, found: [], error: self.class.trouble(e) }
    end

    # @param rows [Array<Hash>] raw explained rows of a recall, the best first
    # @return [Array<Hash>]
    def present(rows)
      rows = rows.select { in_branch?(it["id"]) } if @request.narrow?
      found = rows.flat_map { Row.of(it, @data) }.uniq(&:thing)
      found.select { @request.wanted?(it.thing.first) }.first(@request.limit).map(&:brief)
    end

    class << self
      # What a recall finds counts as accessed, and the recall is logged
      def memory(strategy, &) = Memory.with(ROBOTS[strategy], &)

      # @return [String] what is missing, in words the page can show
      def trouble(error, config = HTM.config)
        embedding, tag = config.embedding.model, config.tag.model
        case error
        when HTM::EmbeddingError          then "The embedding model does not answer, and this search needs it. Load #{embedding} in LM Studio, then search again."
        when HTM::TagError                then "The model that reads your question for tags does not answer. Load #{tag} in LM Studio, then search again."
        when HTM::CircuitBreakerOpenError then "A model this search needs did not answer several times, so HTM waits a minute before it asks again. It needs #{embedding} and, for the hybrid search, #{tag}."
        else "HTM could not search: #{error.message}"
        end
      end
    end

    private

    # HTM's own reading of the options: it says what is wrong with them
    def build(strategy)
      HTM::RecallQuery.build(@request.query, explain: true, **@request.options(strategy, @data)).tap(&:search_scope)
    rescue HTM::Error, ArgumentError => e
      raise Refused, "HTM cannot read this: #{e.message}"
    end

    def unknown_entity
      name = @request.entity
      name if name && !self.class.entity_named(name, @data)
    end

    # @return [String] the Ruby that asks the same
    def call_text
      options = @request.options(:hybrid, @data).map { |name, value| "#{name}: #{value.inspect}" }
      "htm.recall(#{[ @request.query.inspect, *options, 'explain: true' ].join(', ')})"
    end

    def in_branch?(id)
      article = @data.article_of(id) or return false
      branch = @request.branch
      article.tag_ids.any? { TagPath.within?(@data.tag(it).name, branch) }
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    def elapsed(started) = ((clock - started) * 1000).round
  end
end
