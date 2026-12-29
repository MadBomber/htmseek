# frozen_string_literal: true

require "robot_lab/durable"
require_relative "footing"
require_relative "text"

module Htmseek
  module Crew
    # An answer that was kept, found again for a later question. The crew wrote
    # it itself, so it proves nothing: it is shown beside the page, and only
    # the memories it rests on are read again.
    #
    # footing: see Footing
    Earlier = Data.define(:id, :question, :text, :page, :footing) do
      # @return [Array<Integer>] what it cites
      def memory_ids = footing.memories

      # @return [Hash] for the page
      def card = { id:, question:, page:, sentence: Text.shorten(text, 300) }
    end

    # The answers someone chose to keep: HTM memories of status "inferred" in
    # the collection's other namespace, read and written with robot_lab-durable's adapter.
    #
    # HTM links no memory to one in another namespace, so an answer names the
    # memories and articles it rests on in its metadata, and not as evidence.
    class Kept
      ROBOT = "Atlas Crew"
      # How many answers are looked at: only some of them hold
      LOOKED_AT = 50

      # @param namespace [String] see ::Collection#answers_namespace
      # @param pages [Pages, nil] where the pages are that the answers were kept of
      def initialize(namespace, pages: nil)
        @namespace = namespace
        @pages     = pages
        @adapter   = nil
      end

      # Keeps the statements that held up, and only those
      #
      # @param page [Hash] a finished page, see Run#page
      # @return [Integer] the id of the memory
      def keep(page)
        answer = page[:answer]
        sound  = self.class.sound(answer)
        text   = "#{page[:asked]}\n\n#{sound.map { plain(it[:text]) }.join("\n")}"
        adapter { it.htm.remember(text, status: :inferred, confidence: confidence(answer[:counts]), metadata: metadata(page, sound)) }
      end

      # @param answer [Hash] see Answer#to_h
      # @return [Array<Hash>] the claims that were checked and are supported
      def self.sound(answer) = answer.to_h[:blocks].to_a.flat_map { it[:claims] }.select { HELD.include?(it[:verdict]) }

      # Forgets a kept answer; HTM can restore it
      def let_go(node_id)
        adapter { it.htm.forget(node_id) }
      rescue HTM::NotFoundError
        nil # someone else did
      end

      # @param question [String]
      # @param ignored [Array<String>] see Briefing
      # @param reach [Reach]
      # @return [Array<Earlier>] at most two, and only those that share half of the question's words and hold within reach
      def recall(question, reach:, ignored: Text::NONE)
        adapter do |durable|
          near = durable.recall(query: question, limit: LOOKED_AT, strategy: :hybrid).select { Text.shared(it.content, question, ignored) >= 0.5 }
          within(reach, near).first(2)
        end
      rescue StandardError => e
        HTM.logger.warn "HTMseek: kept answers: #{e.class}: #{e.message}"
        []
      end

      private

      # @param entries [Array<RobotLab::Durable::Entry>]
      # @return [Enumerator::Lazy<Earlier>] those that hold there; no more are read than are used
      def within(reach, entries) = entries.lazy.filter_map { earlier(it) }.select { reach.holds?(it.footing) }

      # It searches anew each time: that somebody forgot an answer in another process is told to nobody here
      def adapter
        Memory.with(ROBOT, namespace: @namespace) do |_htm|
          HTM.with_namespace(@namespace) do
            @adapter ||= connect
            @adapter.htm.long_term_memory.clear_cache!
            yield @adapter
          end
        end
      end

      # Goes on the crew's own HTM instance: a new memory gets its embedding and nothing else
      module NoTags
        private

        def enrich(result, **)
          HTM::JobAdapter.enqueue(HTM::Jobs::GenerateEmbeddingJob, node_id: result[:node_id]) if result[:is_new]
        end
      end

      # @param page [Hash]
      # @param sound [Array<Hash>] its claims that held up
      def metadata(page, sound)
        id, question, answer = page.values_at(:id, :asked, :answer)
        { "source" => "atlas_crew", "category" => "fact", "reasoning" => reasoning(answer, sound.size), "question" => question,
          "page" => id, **Footing.noted(page, sound),
          # Says that its tags are settled, so that a later tag run leaves it alone, too. Tags are
          # shared by all namespaces, and a model's would stay when this memory is forgotten.
          HTM::EnrichmentStamp::KEY => { HTM::EnrichmentStamp::TAGS.to_s => tags_settled } }
      end

      # HTM's stamp for tags, as HTM writes it: the time, and the domain it was made under
      def tags_settled(now: Time.now) = { "at" => now.utc.iso8601(6), **HTM::EnrichmentStamp.domain_details(HTM::EnrichmentStamp::TAGS) }

      def connect
        RobotLab::Durable::Adapter.new(robot_name: ROBOT).tap do |durable|
          htm = durable.htm
          Library.name_tags(htm, nil)
          htm.extend(NoTags)
        end
      end

      # @param entry [RobotLab::Durable::Entry] it does not carry all of the metadata
      # @return [Earlier, nil] nil when somebody forgot it meanwhile
      def earlier(entry)
        id, content    = entry.to_h.values_at(:node_id, :content)
        question, text = content.split("\n\n", 2)
        about          = noted(id) or return
        Earlier.new(id:, question:, text: text || content, page: about["page"], footing: Footing.of_memory(about))
      end

      # Of an answer that was kept before it was noted whether a chart counted, its page still says that
      #
      # @param id [Integer]
      # @return [Hash, nil] the metadata
      def noted(id)
        node  = HTM::Models::Node.with_ids([ id ]).first or return
        about = node.metadata.to_h
        page  = @pages&.find(about["page"]) unless about.key?("charts")
        page ? { **about, **Footing.noted(page, self.class.sound(page[:answer])) } : about
      end

      def plain(text) = text.gsub(Answer::CITATION, "").gsub("**", "").squeeze(" ").gsub(/ (?=[.,;])/, "").strip

      # The share of all the writer said that held up. Never quite sure.
      def confidence(count) = [ (count[:supported] + count[:corrected]).fdiv(count[:stated] + count[:removed]), 0.95 ].min.round(2)

      # @param held [Integer] statements that held up
      def reasoning(answer, held)
        counts = answer[:counts]
        all    = counts[:stated] + counts[:removed]
        "The crew wrote this from #{Text.plural(answer[:article_ids].size, 'article')}. These #{held} of its #{all} statements were checked against their sources and supported" \
          "#{'; the others are left out' if held < all}."
      end
    end
  end
end
