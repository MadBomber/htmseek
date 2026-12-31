# frozen_string_literal: true

module Htmseek
  # The words of the pages and of the robots. A word that is nil has no
  # neutral form: the sentence that needs it is left out.
  #
  # reader    - who asks: "medical researcher"
  # documents - what is read, in the plural: "medical articles"
  # mentions  - what is named in them, in the plural: "genes, diseases and drugs"
  # examples  - Array of searches and questions to try
  # subject   - what a question may be about: "medicine"; nil: anything
  # looked_up - the same as mentions, as the page says it of the cataloguer; nil: mentions. The robots are told mentions.
  # hub       - a name that nearly every text has, as an example of one: "Down syndrome"
  # dated     - an example of a day that a text names beside its own: "the day a trial was registered"
  class Wording < Value.define(reader: "reader", documents: "documents", mentions: "names", examples: [], subject: nil, looked_up: nil, hub: nil, dated: nil)
    # @return [String] what is read in one word, in the plural: "articles"
    def noun = documents.split.last
  end

  # What only the robots are told, beside the Wording: they are small models,
  # and follow examples from the field more surely than rules. What is left out
  # is neutral, or made of the domain's kinds.
  #
  # topic    - what two texts must agree in to be about the same: "disease"
  # act      - what is done or happens in them: "treatment"
  # named    - Hash, in order: what a question may name, one => many: { "gene" => "genes" }. {}: the kinds
  # sought   - Array, in order: what a question may ask for all of: "drugs". []: the kinds
  # listing  - an example of such a question and how to look it up, in whole sentences; nil: none
  # types    - Hash: a kind => what else it stands for: { "chemical" => "drugs" }
  # subjects - Array of two subjects as examples, each one word: %w[leukemia exercise]; []: none
  # numbered - Regexp of names that a number is a part of: "grade 2". Their numbers are not held against the source.
  # ignored  - Array of words that are in every text of the field and tell none from another, in small letters: %w[patient patients]
  # closing  - Regexp of a last sentence that is not about what was found: "copyright"
  class Briefing < Value.define(topic: "subject", act: "event", named: {}, sought: [], listing: nil, types: {}, subjects: [],
                                numbered: /\b(?:type|phase|grade|version)[- ]\d+\b/i, ignored: [], closing: /copyright|©/i)
    # @return [Hash] what the words and the numbers of a text are read with
    def reading = { numbered:, ignored: }

    # @return [Array<String>] what is not possible, in words
    def problems
      [ *[ :numbered, :closing ].reject { public_send(it).is_a?(Regexp) }.map { "#{it} is no Regexp" },
        *("subjects must be two or none" unless [ 0, 2 ].include?(subjects.to_a.size)),
        *wordless.map { "#{it} must be words, and not empty" } ]
    end

    private

    # @return [Array<Symbol>] what holds something else than words. Only listing may be nil
    def wordless
      said = { topic: [ topic ], act: [ act ], named: named.to_a, sought: sought.to_a, listing: [ listing ].compact, types: types.to_a, subjects: subjects.to_a, ignored: ignored.to_a }
      said.reject { |_, words| words.flatten.all? { it.is_a?(String) && !it.strip.empty? } }.keys
    end
  end

  # A question that the relations can answer
  #
  # pattern - Regexp that recognises it, with the name in a capture called name: /\Awhat treats (?<name>.+?)\??\z/i
  # asks    - the type of the name that is in the question, and answers the type of what is looked for
  # text    - the question as it is offered, %s being the name: "What treats %s?"
  class QuestionForm < Value.define(:pattern, :asks, :answers, :text)
    # @param question [String]
    # @return [String, nil] the name it asks about; nil when it is another question
    def name_in(question) = pattern.match(question)&.[]("name")

    # @return [Array<String>] what is not possible, in words
    def problems
      wrong = if !named? then 'has no named capture "name"'
      elsif !text.include?("%s") then "has a text without %s"
      elsif name_in(text.sub("%s", "x")) != "x" then "does not recognise its own text"
      end
      [ *("the question #{text.inspect} #{wrong}" if wrong) ]
    end

    private

    def named? = pattern.is_a?(Regexp) && pattern.names.include?("name")
  end

  # A question that the first page makes of what is often together in a topic.
  # The first offer that a topic has something for is taken.
  #
  # text   - with two %s, the names: "What do the trials report about %s in %s?"
  # of     - what the first is: the type of a kind; :term, a term of a vocabulary; or :topic, what the topic is about
  # beside - the type of the second
  # only   - Regexp that the first must match, or nil
  # except - Regexp that it must not, or nil
  class Offer < Value.define(:text, :of, :beside, only: nil, except: nil)
    PLACE = "%s"

    # @param name [String]
    # @return [Boolean] whether it can be the first
    def fits?(name) = (only.nil? || only.match?(name)) && !except&.match?(name)

    # Only the two places are filled: any other percent sign is one
    #
    # @return [String] the question
    def fill(first, second)
      start, middle, ending = text.split(PLACE, -1)
      "#{start}#{first}#{middle}#{second}#{ending}"
    end

    # @return [Array<String>] what is not possible, in words
    def problems
      wrong = "does not have %s twice" unless text.to_s.scan(PLACE).size == 2
      patterns = { only:, except: }.compact.reject { |_, pattern| pattern.is_a?(Regexp) }.keys.map { "has an #{it} that is no Regexp" }
      [ *wrong, *patterns ].map { "the offer #{text.inspect} #{it}" }
    end
  end
end
