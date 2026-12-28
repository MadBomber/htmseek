# frozen_string_literal: true

module Htmseek
  module Enriching
    # Asks an enricher about documents. When that goes wrong with several at once, it is asked about each
    # alone, so that one it cannot cope with does not count against the others.
    class Asking
      # idle     - numbers of the documents that do not need it
      # answers  - number of each that it was asked about => Enrichment or :later
      # problems - number => what went wrong with it
      attr_reader :idle, :answers, :problems

      # @param enricher [Htmseek::Enricher]
      def initialize(enricher)
        @enricher = enricher
        @idle     = []
        @answers  = {}
        @problems = {}
      end

      # @param documents [Array<Stored>]
      # @return [void]
      # @raise [StandardError] what would go wrong with the next document as well. What was said until then is kept.
      def about(documents)
        needed = documents.select { needs?(it) }
        ask(needed) if needed.any?
      end

      private

      def needs?(document)
        @enricher.needs?(document) || (@idle << document.id and false)
      rescue StandardError => e
        blame(document, e)
      end

      def ask(documents)
        nothing = documents.to_h { [ it.id, :later ] }
        answers.merge!(nothing, @enricher.call(documents).slice(*nothing.keys))
      rescue StandardError => e
        documents.one? ? blame(documents.first, e) : each_alone(documents, e)
      end

      def each_alone(documents, error) = everybodys?(error) ? raise(error) : documents.each { ask([ it ]) }

      # @return [false]
      def blame(document, error)
        raise error if everybodys?(error)

        problems[document.id] = error
        false
      end

      def everybodys?(error) = error.is_a?(Unavailable) || HTM::Jobs::Failure.outage?(error)
    end
  end
end
