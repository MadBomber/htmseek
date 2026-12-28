# frozen_string_literal: true

module Htmseek
  module Http
    # Asks one question, on a connection of its own
    class Exchange
      # @return [String] who is asking
      attr_reader :agent

      # @param quiet [Numeric] seconds to connect, and to wait for more
      def initialize(quiet:)
        @network = Network.new(quiet)
        @agent   = Http.agent
      end

      # One time for all of it: a server may send a byte now and then for hours
      # @param question [Question]
      # @param allowance [Allowance]
      # @return [Reply, :unchanged]
      def call(question, allowance) = allowance.spend { ask(question) }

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
