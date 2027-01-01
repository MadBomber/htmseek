# frozen_string_literal: true

require "robot_lab"
require_relative "chart"

module Htmseek
  module Crew
    # Someone pressed Stop
    class Stopped < StandardError; end

    # What the robots can do. Few, with few parameters, for a small model.
    #
    # The first line of every result is a sentence for whoever watches; the
    # model reads all of it. Most end the robot's turn (halt), so that a
    # robot costs one call to the model.
    module Tools
      # What the tools of one run have in common
      class Tool < RobotLab::Tool
        # A tool is not interrupted: it may be in the middle of a query, and the
        # connection would be of no use to the next one
        def call(...) = Thread.handle_interrupt(Stopped => :never) { super }

        def inspect = "#<#{self.class}>"

        # @param run [Run]
        def initialize(run)
          super()
          @run = run
        end

        # Without the modules it is in, which ruby_llm would put in front
        def name = self.class.name.split("::").last.gsub(/(?<=[a-z])(?=[A-Z])/, "_").downcase

        # A tool whose parameters are told in the words of the domain answers with
        # #shape, and one whose description is with #description
        #
        # @return [Hash] JSON schema
        def parameters_schema = respond_to?(:shape) ? @parameters_schema ||= schema(shape) : super

        private

        attr_reader :run

        # @return [Words]
        def words = run.words

        # @param subject [String]
        # @return [String] in no more words than the question has
        def as_asked(subject) = Text.as_asked(subject, run.asked, words.briefing.ignored)

        # @param shape [Hash] JSON schema
        # @return [Hash] as RubyLLM hands one over that a class declares
        def schema(shape) = SchemaDefinition.new(schema: shape).json_schema

        # @param found [Array<Evidence>]
        # @param wanted [String] decides which sentences of an article are shown
        # @return [String] what is new, in short lines
        def report(found, wanted)
          fresh = run.collect(found)
          return "Found nothing that has to do with it." if found.empty?

          all, new = [ found, fresh ].map(&:size)
          "Found #{Text.plural(all, 'memory', 'memories')}, #{new == all ? 'all' : new} new.\n#{fresh.map { Text.shorten(it.line(wanted, 1), 200) }.join("\n")}"
        end
      end

      # The planner's
      class Plan < Tool
        description "Hands your plan to the crew. Call it once."

        # @param how [String, nil] the plan came about, when the planner did not call this itself
        def initialize(run, how: nil)
          super(run)
          @how = how
        end

        def shape
          { type: "object", required: %w[question searches names chart],
            properties: {
              question: { type: "string", description: 'The question, complete in itself: put in what "they" or "it" stands for' },
              searches: { type: "array", items: { type: "string" }, description: "2 to 4 different search phrases of 2 to 6 words" },
              names: { type: "array", items: { type: "string" }, description: "1 to 3 names of #{words.several_named} the question is about" },
              chart: { type: "boolean", description: "true only if the question asks how many, how often, which are most common, or how something changed over the years" }
            } }
        end

        def execute(question: nil, searches: [], names: [], chart: false)
          plan = run.plan!(question:, searches: Array(searches), names: Array(names), chart: chart == true || chart.to_s == "true")
          halt [ @how, "#{Text.plural(plan[:searches].size, 'search', 'searches')}, #{plan[:chart] ? 'and a chart' : 'no chart needed'}." ].compact.join(": ")
        end
      end

      # The librarian's
      class SearchMemory < Tool
        description "Searches the memory for texts about something."
        parameter :query, type: "string", description: "2 to 6 words"

        def execute(query:) = report(run.library.search(query), query)
      end

      # The librarian's, to choose from what was found
      class Shelve < Tool
        description "Puts the memories that help to answer on the desk of the writer. Call it once."
        parameters({ type: "object", required: %w[ids search_again],
                     properties: { ids: { type: "array", items: { type: "integer" }, description: "4 to 12 numbers of memories, the most helpful first. None if none helps" },
                                   search_again: { type: "string", description: "If something the question asks for is not there: 2 to 5 other words to search for. Else empty" } } })

        def execute(ids: [], search_again: "")
          chosen = run.pool.favor([ ids ].flatten.map { it.to_s.to_i }.uniq.first(12))
          again  = search_again.to_s.strip
          run.look_again!(again)
          halt "Put #{Text.plural(chosen.size, 'memory', 'memories')} on the writer’s desk#{", and wants more about “#{again}”" unless again.empty?}."
        end
      end

      # The librarian's, used in its name before the searches
      class KeptAnswers < Tool
        description "Looks for answers that were kept."
        parameter :query, type: "string", description: "The question"

        def execute(query:)
          library = run.library
          found   = library.kept(query)
          run.earlier!(found)
          run.collect(library.memories(found.flat_map(&:memory_ids).uniq), weight: 0.3)
          told(found)
        end

        private

        # @param found [Array<Earlier>]
        def told(found)
          return "No answer that was kept is about this." if found.empty?

          "Found #{Text.plural(found.size, 'kept answer')}: #{found.map(&:question).join(' / ')}"
        end
      end

      # Any robot's, to say that nothing needs to be done
      class Enough < Tool
        description "Says that nothing more is needed."
        parameter :reason, type: "string", description: "Why, in under 12 words"

        def execute(reason: "")
          said = Text.shorten(reason.to_s.strip, 160)
          halt(said.empty? ? "Nothing more is needed." : said)
        end
      end

      # The cataloguer's
      class LookUp < Tool
        parameter :name, type: "string", description: "The name"

        def description = "Looks up one #{words.one_named} by its name."

        def execute(name:)
          found = run.library.entity(name, about: run.asked)
          return halt("The memory knows nothing by the name #{name}.") unless found

          run.collect(found[:evidence], weight: 0.6)
          halt "#{found[:entity].name}: in #{Text.plural(found[:articles], 'article')}, most often with #{found[:related].first(4).join(', ')}."
        end
      end

      # The cataloguer's, for questions that ask for all of a kind
      class ListEntities < Tool
        def description
          examples = words.sought.first(2).map { %("which #{it}") }.join(" or ")
          "Lists everything of one type in the articles about something, for questions like #{examples}."
        end

        def shape
          { type: "object", required: %w[about type],
            properties: { about: { type: "string", description: "What the articles are about, one or two words#{words.subjects.first&.then { ", such as #{it}" }}" },
                          type: { type: "string", enum: words.types.keys,
                                  description: [ "The type of the things that are asked for, not of the subject", words.stand_for ].compact.join(". ") } } }
        end

        def execute(about:, type:)
          kind = words.types[type] or return halt("There is no type #{type}.")

          about = as_asked(about)
          found = run.library.entities(about:, type:)
          return halt("No #{kind} in articles about #{about}.") if found.empty?

          run.collect(found.filter_map { it[:evidence] }, weight: 0.8)
          # A list to answer from; where the question is about numbers, the analyst draws the one chart
          draw(about, type) unless run.plan[:chart]
          halt "Found #{found.size} #{kind} in articles about #{about}: #{Text.some(found.map { it[:entity].name }, 5)}."
        end

        private

        def draw(about, type) = run.draw { |number| Chart.build(run.data, shows: "entities", about:, type:, number:, by: "cataloguer", query: run.reach.query) }
      end

      # The analyst's. The model says what to count; Chart counts.
      class DrawChart < Tool
        description "Draws one chart. The numbers are counted for you."

        def shape
          menu = Chart.menu(words)
          { type: "object", required: %w[shows about],
            properties: { shows: { type: "string", enum: menu.keys, description: menu.map { |key, text| "#{key}: #{text}" }.join("; ") },
                          about: { type: "string", description: about_told }, **type_told } }
        end

        def execute(shows:, about: "", type: nil)
          about = each_as_asked(about)
          chart = run.draw { |number| Chart.build(run.data, shows:, about:, type: (type unless type.to_s.empty?), number:, query: run.reach.query) }
          return halt("There is nothing to count about #{about}.") unless chart

          halt "Drew “#{chart.title}”, #{Text.plural(chart.article_ids.size, 'article')}."
        rescue ArgumentError => e
          e.message
        end

        private

        # @return [String] what the parameter is for
        def about_told
          one, other = words.subjects
          "What the articles are about, one or two words#{", such as #{other}" if other}. Empty for all articles. " \
            "To compare over the years: #{other ? "#{other} vs #{one}" : "one vs the other"}"
        end

        # @return [Hash] the parameter for the type of entity; none when the domain has none to choose from
        def type_told
          types = words.types.keys
          types.empty? ? {} : { type: { type: "string", enum: types, description: [ "Only for entities", words.also_for ].compact.join(". ") } }
        end

        # @param about [String, nil] one subject, or some: "exercise vs leukemia"
        # @return [String] each in no more words than the question has
        def each_as_asked(about)
          about.to_s.split(/(\s+(?:vs\.?|versus|and)\s+|\s*[,;]\s*)/i).each_slice(2).map { |name, joint| "#{as_asked(name)}#{joint}" }.join
        end
      end

      # The skeptic's, used in its name when a claim has been checked: it puts the
      # check in the trace and in the log
      class Verdict < Tool
        description "Your verdict on one claim."
        parameters({ type: "object", required: %w[claim verdict],
                     properties: { claim: { type: "string" }, verdict: { type: "string" }, problem: { type: "string" } } })

        SAYS = { "supported" => "Its sources say this", "corrected" => "Put right", "partly" => "Only in part", "unsupported" => "Struck out" }.freeze

        def execute(claim:, verdict:, problem: nil) = "#{SAYS.fetch(verdict)}#{": #{problem}" if problem}"
      end
    end
  end
end
