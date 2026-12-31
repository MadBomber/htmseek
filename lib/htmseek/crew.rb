# frozen_string_literal: true

require_relative "crew/library"
require_relative "crew/kept"
require_relative "crew/model"
require_relative "crew/run"
require_relative "crew/run_log"
require_relative "crew/pages"
require_relative "crew/office"
require_relative "crew/starters"

module Htmseek
  # A network of six robots (robot_lab) that answers a question from the
  # memory: the planner makes searches of it, the librarian and the cataloguer
  # look things up, the analyst draws a chart if one helps, the writer writes
  # from what they found, and the skeptic holds each claim against its source.
  #
  # What must be right is not left to them. Ruby counts, draws, checks that a
  # cited memory was found, and compares numbers.
  #
  # There is one crew, and one question at a time, as there is one model. Each
  # collection has an Office of its own, with the pages that were written there.
  module Crew
    # The crew is at work on another question
    class Busy < StandardError; end
    # A question that cannot be asked. The message is for the page.
    class Refused < StandardError; end

    @guard = Mutex.new

    class << self
      attr_writer :model

      def model = @model ||= Model.new

      # @param collection [#id, #slug, #answers_namespace]
      # @return [Office]
      def for(collection) = offices[collection]

      # @return [PerCollection] of Office
      def offices = @offices ||= PerCollection.new { Office.new(it.slug, it.answers_namespace) }

      # @return [Run, nil] the one at work, wherever it was asked for
      def current = @guard.synchronize { @run }

      # Puts the crew to work, in a thread of its own
      #
      # @yieldreturn [Run]
      # @return [Run]
      # @raise [Busy]
      def start
        @guard.synchronize do
          busy! if @run

          @run = yield
          Thread.new(@run) { work(it) }
          @run
        end
      end

      # @raise [Busy] when it is at work
      # @return [nil]
      def free! = @guard.synchronize { busy! if @run }

      # The crew can be asked again
      #
      # @param run [Run] unless another is at work by now
      def free(run) = @guard.synchronize { @run = nil if @run.equal?(run) }

      # @return [Integer] characters a question may have
      def longest = Settings.get("core", "question_length")

      # @return [String] the question as it is asked
      # @raise [Refused]
      def askable(question)
        question = question.to_s.squeeze(" \n\t").strip
        raise Refused, "Type a question first." if question.empty?
        raise Refused, "That is too long for one question. Shorten it to #{longest} characters." if question.size > longest

        question
      end

      private

      def busy! = raise(Busy, "The crew is still working on a question in another collection. Wait for it, or stop it first.")

      # Whatever goes wrong, the crew is free afterwards
      def work(run)
        run.go
      rescue StandardError => e
        HTM.logger.error "HTMseek crew: #{e.class}: #{e.message}\n#{e.backtrace.first(8).join("\n")}"
      ensure
        free(run)
      end
    end
  end
end
