# frozen_string_literal: true

module Htmseek
  module Crew
    # Where the crew is asked about one collection, and what it wrote there
    class Office
      attr_reader :pages, :kept, :crew

      # @param slug [String] names the folder of the pages
      # @param answers [String] the namespace of the answers that are kept
      # @param pages [Pages]
      # @param kept [Kept]
      def initialize(slug, answers, pages: Pages.new(File.join(Pages::FOLDER, slug)), kept: Kept.new(answers))
        @crew  = "#{answers}_crew"
        @pages = pages
        @kept  = kept
      end

      # @return [Run, nil] the one at work, if it was asked for here
      def current = Crew.current&.then { it if it.crew == crew }

      # Puts the crew to work
      #
      # @param question [String]
      # @param after [String, nil] id of the page the question follows up on
      # @yieldreturn [Reach] what the crew may read. Looked up only for a question that can be asked, by a crew that has time
      # @return [Run]
      # @raise [Refused, Busy]
      def ask(question, after: nil)
        question = askable(question)
        reach    = yield
        Crew.start do
          run = Run.new(question, reach:, crew:, model: Crew.model, library: Library.new(reach, kept:), parent: after && parent(after, reach),
                                  finished: ->(page) { finished(page, run) })
        end
      rescue Busy => e
        mine = current&.question
        raise e, mine ? "The crew is still working on “#{mine}”. Wait for it, or stop it first." : e.message
      end

      # @param limit [Integer]
      # @return [Array<Hash>] see RunLog.runs
      def runs(limit:, **) = RunLog.runs(crew, limit:, pages: pages.list(limit: 200), **)

      # Keeps an answer as a memory, or lets it go again
      #
      # @param page [Hash]
      # @return [Hash] the page, with kept: the id of the memory or nil
      def keep(page, keep: true)
        keep ? keep!(page) : let_go(page)
        pages.save(page)
      end

      # Removes a page, and the memory that was made of it: without the page
      # nobody could let go of that any more
      #
      # @param id [String]
      # @return [Boolean] whether there was such a page
      def remove(id)
        page = pages.find(id) or return false
        let_go(page)
        pages.remove(id)
      end

      private

      # @return [String] the question
      # @raise [Refused] also while a person holds the work of the models
      # @raise [Busy]
      def askable(question)
        Crew.askable(question).tap do
          ::ImportQueue.refusal&.then { |held| raise Refused, held }
          Crew.free!
        end
      end

      # @param id [String]
      # @param reach [Reach]
      # @return [Hash, nil] the page; without its answer when that rests on something out of reach
      def parent(id, reach)
        page   = pages.find(id) or return
        answer = page[:answer].to_h
        cited  = answer[:blocks].to_a.flat_map { it[:claims] }.flat_map { it[:cites].to_a }
        reach.holds?(answer[:article_ids].to_a, cited) ? page : page.merge(answer: nil)
      end

      # @raise [Refused] when nothing on the page may become a memory
      def keep!(page)
        raise Refused, "There is no answer to keep on this page." unless page[:state] == "answered"
        raise Refused, "Nothing on this page was checked and supported, so there is nothing to keep." if Kept.sound(page[:answer]).empty?

        page[:kept] ||= kept.keep(page)
      end

      def let_go(page)
        node = page[:kept] or return
        kept.let_go(node)
        page[:kept] = nil
      end

      # The page is written before the crew is free, so that a follow-up finds it
      def finished(page, run)
        pages.save(page)
      ensure
        Crew.free(run)
      end
    end
  end
end
