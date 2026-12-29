# frozen_string_literal: true

require "forwardable"
require_relative "brief"
require_relative "events"
require_relative "shift"
require_relative "heard"
require_relative "desk"
require_relative "course"

module Htmseek
  module Crew
    # One question on its way through the crew: what was planned, found, drawn
    # and written so far, and the events about it. It goes on by itself in a
    # thread, so a page that is closed and opened again can follow it from the start.
    class Run
      extend Forwardable

      def_delegators :@brief, :id, :crew, :question, :parent, :reach, :data, :library, :about, :earlier, :words
      def_delegators :@events, :follow
      def_delegators :@robots, :stopped?, :over?, :during, :trouble, :trouble!
      def_delegators :@desk, :look_again, :look_again!, :pool, :plan, :charts, :answer, :network, :state, :verdicts, :verdict!, :unanswered!, :judge!, :chart_facts

      # @param question [String]
      # @param given [Hash] see Brief. reach:, library:, model:; parent: the page this follows up on;
      #   finished: gets the page at the end, before the last event
      def initialize(question, **given)
        @brief  = Brief.new(question:, **given)
        @events = Events.new(@brief)
        @robots = Shift.new(@events)
        @desk   = Desk.new(words: @brief.words)
      end

      # Goes through the crew
      # @return [self]
      def go
        model = @brief.model
        emit(:start, id:, question:, **reach.card, parent: @brief.parent_link, model: model.name, members: Course::MEMBERS.keys)
        Course.new(self, @desk, model).go
        close
        self
      end

      # ── for the page ──

      # @param name [Symbol] the event
      def emit(name, payload = {}) = @events.add(name, payload)

      # Stops the robot that is at work, too
      #
      # @return [Object, nil] nil when the run is over already
      def stop! = @events.synchronize { @robots.stop! unless @events.closed? }

      # For error messages: not all that it holds
      def inspect = "#<#{self.class} #{id} #{state}>"

      # @return [Hash] all there is to show and to keep. steps: the tool calls,
      #   as they were told to the page; run_id: the run's name in RunLog
      def page
        { id:, question:, asked:, **reach.card, revision: reach.revision, parent: @brief.parent_link, at: @brief.at.iso8601, seconds: @brief.elapsed, state:, message: @desk.message, model: @brief.model.name,
          plan:, charts: @desk.shown_charts.map(&:card), answer: answer && @desk.answer_card, markdown: (answer.markdown(asked) if answer && !answer.empty?),
          evidence: @desk.evidence(asked), earlier: @desk.earlier, crew: @events.reports, steps: @events.steps, run_id: @desk.run_id }
      end

      # ── for the crew ──

      # The question as the planner understood it
      def asked = plan&.dig(:question) || question

      # @param wishes [Hash] see Brief#plan
      # @return [Hash] the plan
      def plan!(**wishes)
        @desk.plan = @brief.plan(**wishes)
        @desk.share(:plan, plan)
        emit(:plan, plan)
        plan
      end

      # Puts memories on the desk
      # @return [Array<Evidence>] the new ones
      def collect(found, weight: 1.0)
        fresh = pool.add(found, weight:)
        emit(:evidence, items: fresh.map { it.card(asked) }) if fresh.any?
        fresh
      end

      # Answers that were kept are shown beside the page. They prove nothing.
      #
      # @param found [Array<Earlier>]
      def earlier!(found)
        return if found.empty?

        cards = @desk.earlier = found.map(&:card)
        emit(:earlier, items: cards)
      end

      # Two robots may draw at the same time, so the number is given here
      #
      # @yieldparam number [Integer] of the new chart
      # @yieldreturn [Chart, nil]
      # @return [Chart, nil]
      def draw
        @events.synchronize do
          chart = yield(charts.size + 1) or return
          same  = charts.find { it.like?(chart) } and return same # both drew it

          charts << chart
          emit(:chart, chart.card)
          chart
        end
      end

      # @param text [String] as the writer wrote it
      # @param only [Integer, nil] see Answer#initialize
      def answer!(text, only: nil)
        @desk.answer!(text, only:)
        emit(:answer, @desk.answer_card.merge(final: false))
      end

      # What robot_lab's hooks report
      #
      # @param robot [Symbol]
      # @param event [RobotLab::Web::Event]
      def heard(robot, event) = Heard.new(robot, event, words.types).event&.then { |name, payload| emit(name, payload) }

      private

      def close
        page = @events.synchronize { self.page }
        @brief.finished.call(page)
        emit(:page, page)
      ensure
        @events.close
      end
    end
  end
end
