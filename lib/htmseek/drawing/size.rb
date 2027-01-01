# frozen_string_literal: true

module Htmseek
  class Drawing
    # How much of a search is drawn: the first so many of its documents, and the most shared of what they share.
    # Whoever looks at the graph chooses both. The address of the question has them, and the browser keeps them
    # (public/js/graph/size.js); they are no part of the search, and a link to it does not have them.
    #
    # documents, shared - most of each
    # most - of documents, that anybody may choose
    Size = Data.define(:documents, :shared, :most) do
      # @param documents [String, nil] as in the address: a number, or "all" for as many as anybody may choose; nil: nobody chose
      # @param shared [String, nil] a number
      # @param settings [Hash] of the core
      # @return [Size] never more than may be chosen
      # @raise [Query::Malformed] for what is neither
      def self.read(documents: nil, shared: nil, settings: Settings.section("core"))
        most   = settings["graph_most"]
        wanted = documents == "all" ? most : number(documents, "documents") || settings["graph_limit"]
        new(documents: [ wanted, most ].min, shared: [ number(shared, "shared") || self::SHARED.first, self::SHARED.last ].min, most:)
      end

      # @return [Integer, nil] nil when nothing was said
      def self.number(text, name)
        return if text.nil?

        text.to_s[/\A[1-9]\d{0,5}\z/]&.to_i || raise(Query::Malformed, "\"#{name}\" has to be a number of what is drawn.")
      end
      private_class_method :number

      # What the page offers for a search
      #
      # @param total [Integer] documents that it finds
      # @param shared [Integer] things that those which are drawn share
      # @return [Hash] documents: and shared:, numbers in ascending order. The last of the documents is all that can be
      #   drawn of the search; nothing is offered where there is nothing to choose
      def choices(total:, shared:)
        last = [ total, most ].min
        { documents: offered([ *self.class::DOCUMENTS, documents ].select { it < last }, last),
          shared: offered(self.class::SHARED.take_while { it < shared }, self.class::SHARED.find { it >= shared }) }
      end

      private

      def offered(fewer, last) = fewer.any? ? [ *fewer, *last ].uniq.sort : []
    end
    Size::DOCUMENTS = [ 30, 60, 120, 250 ].freeze
    Size::SHARED    = [ 28, 60, 120 ].freeze # 28: that many can be told apart at a glance
  end
end
