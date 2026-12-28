# frozen_string_literal: true

require_relative "caretakers_words"
require_relative "health_lists"
require_relative "health_findings"
require_relative "health_numbers"

module Htmseek
  # How the memory is doing, as findings: what was seen, what it means and
  # what one could do about it. Numbers reads the database; Findings turns
  # them into sentences, so each finding can be tested with numbers made up.
  module Health
    # level: good (nothing to do), know (worth knowing) or act (worth doing something about)
    Finding = Data.define(:id, :level, :title, :meaning, :advice, :figure) do
      def initialize(advice: nil, figure: nil, **) = super
    end

    LEVELS = %w[act know good].freeze

    # A collection's report, until its revision is another
    Kept = Data.define(:revision, :report)

    @guard   = Mutex.new
    @reports = {}

    class << self
      # @param collection [#id, #namespace, #answers_namespace, #revision]
      # @return [Hash] findings:, coverage:, storage:, read_at:
      def report(collection)
        id, revision = collection.id, collection.revision
        @guard.synchronize do
          kept = @reports[id]
          kept = @reports[id] = Kept.new(revision:, report: read(collection)) unless kept&.revision == revision
          kept.report
        end
      end

      # The same, after reading the database again
      def fresh_report(collection)
        @guard.synchronize { @reports.delete(collection.id) }
        report(collection)
      end

      # Forgets all reports; for tests
      def reset! = @reports.clear

      # @param collection [#namespace, #answers_namespace, #ground]
      # @return [Hash]
      def read(collection)
        spaces = [ collection.namespace, collection.answers_namespace ]
        ground = collection.ground
        HTM.with_namespace(spaces.first) { build({ **Numbers.new(spaces:, lists: Lists.of(ground)).read, dated: dated(ground[:domain]) }) }
      end

      # @param domain [String]
      # @return [String, nil] see Wording#dated
      def dated(domain) = Htmseek.registry.domain(domain)&.wording&.dated

      # @param numbers [Hash] see Numbers#read, and dated:
      # @return [Hash]
      def build(numbers)
        findings = Findings::KINDS.filter_map { Findings.public_send(it, numbers) }
        { findings: findings.sort_by.with_index { |finding, at| [ LEVELS.index(finding.level), at ] }.map(&:to_h),
          coverage: numbers[:coverage], storage: numbers[:storage], namespaces: numbers[:namespaces], read_at: Time.now.iso8601 }
      end
    end
  end
end
