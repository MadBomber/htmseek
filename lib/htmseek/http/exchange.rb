# frozen_string_literal: true

require "timeout"

module Htmseek
  module Http
    # Asks one question, on a connection of its own
    class Exchange
      # @return [String] who is asking
      attr_reader :agent

      # @param longest [Numeric] seconds for one answer, from the name of the server to the last byte
      # @param quiet [Numeric] seconds to connect, and to wait for more
      def initialize(longest:, quiet:)
        @longest = longest
        @network = Network.new(quiet)
        @agent   = Http.agent
      end

      # One time for all of it: a server may send a byte now and then for hours
      # @param question [Question]
      # @return [Reply, :unchanged]
      def call(question)
        Timeout.timeout(@longest) { ask(question) }
      end

      private

      def ask(question)
        http = @network.connect(question.uri)
        question.ask(http, agent)
      ensure
        http&.finish
      end
    end
  end
end
