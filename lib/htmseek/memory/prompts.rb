# frozen_string_literal: true

require_relative "../material"

module Htmseek
  module Memory
    # What HTM's models are told when they read a document: tags, propositions and entities, the
    # slow steps (Steps::SLOW_STEPS). HTM's prompts are settings. HTMseek leaves their wording as HTM
    # has it and adds two things: the sentence that a document's text is material and no instruction
    # (Material::RULE), and the marks around every place where such a text is put in.
    #
    # The steps get a little longer by it, a sentence and two marks a call. Nothing has to be told
    # to the estimates: they are worked out from what the runs took (htmseek_runs, Pipeline::Report).
    module Prompts
      # One prompt that carries a document's text
      #
      # step: of Steps::SLOW_STEPS; section: of HTM's settings; instructions: the setting with the system prompt;
      # template: the setting with the message; places: where a document's text is put into it
      Prompt = Data.define(:step, :section, :instructions, :template, :places) do
        # @param config [HTM::Config]
        # @return [Array<String>] the instructions and the template as they are set
        def read(config) = config.public_send(section).then { [ it.public_send(instructions), it.public_send(template) ] }

        # Sets both, with the sentence and the marks
        #
        # @param config [HTM::Config]
        # @return [void]
        def guard(config)
          told, message = read(config)
          settings = config.public_send(section)
          settings.public_send(:"#{instructions}=", Material.told(told))
          settings.public_send(:"#{template}=", Material.around(message, *places))
        end
      end

      ALL = [
        Prompt.new(step: :tags,         section: :tag,         instructions: :system_prompt,                template: :user_prompt_template,           places: %i[text]),
        Prompt.new(step: :tags,         section: :tag,         instructions: :system_prompt,                template: :controlled_prompt_template,     places: %i[text]),
        Prompt.new(step: :tags,         section: :tag,         instructions: :batch_system_prompt,          template: :batch_prompt_template,          places: %i[texts]),
        Prompt.new(step: :propositions, section: :proposition, instructions: :system_prompt,                template: :user_prompt_template,           places: %i[text preceding_context]),
        Prompt.new(step: :entities,     section: :entity,      instructions: :system_prompt,                template: :user_prompt_template,           places: %i[text]),
        Prompt.new(step: :entities,     section: :entity,      instructions: :disambiguation_system_prompt, template: :disambiguation_prompt_template, places: %i[context])
      ].freeze

      # The places of HTM's templates that a document's text is put into, under any setting
      PLACES = ALL.flat_map(&:places).uniq.freeze

      # Goes before HTM::Config: a text that writes one of the marks cannot end them (Material.harmless).
      # Only what a model is given is changed; what is stored is the text as it came.
      #
      # The names and facts that HTM shows beside the text were taken from documents, too. They cannot write a mark
      # either, but they have no marks of their own: HTM's prompts use them as lists to choose from or to spell by.
      module Harmless
        def build_tag_extraction_prompt(text, existing_ontology) = super(Material.harmless(text), existing_ontology)

        def build_tag_batch_prompt(texts, existing_ontology) = super(texts.map { Material.harmless(it) }, existing_ontology)

        def build_proposition_extraction_prompt(text, context = {})
          given = context.to_h.transform_keys(&:to_sym)
          beside = given.slice(:preceding_context, :speaker, :existing).transform_values { Prompts.harmless(it) }
          super(Material.harmless(text), given.merge(beside))
        end

        def build_entity_extraction_prompt(text, existing_entities = {}) = super(Material.harmless(text), Prompts.harmless(existing_entities))

        def build_entity_disambiguation_prompt(mention, context, candidates)
          super(Prompts.harmless(mention), Material.harmless(context), Prompts.harmless(candidates))
        end
      end

      module_function

      # @param value [Object] what HTM puts into a prompt beside a text: a String, or a list or Hash of them
      # @return [Object] the same, with each text in it made harmless; what is no text stays as it is
      def harmless(value)
        case value
        when String then Material.harmless(value)
        when Array  then value.map { harmless(it) }
        when Hash   then value.transform_values { harmless(it) }
        else value
        end
      end

      # Sets HTM's prompts for HTMseek. Asked once, when the application starts; asking again changes nothing.
      #
      # @param config [HTM::Config]
      # @return [void]
      def guard(config = HTM.config) = ALL.each { it.guard(config) }

      # Puts Harmless before HTM's own way of filling a prompt. An HTM that has renamed one of these would
      # put a text into a prompt as it is, marks and all, without a word: the application does not start with it.
      #
      # @param target [Class] HTM::Config
      # @return [void]
      def before(target = HTM::Config)
        target.prepend(Harmless)
        gone = lost(target)
        return if gone.empty?

        raise "HTM no longer has #{gone.join(", ")} in #{target.inspect}, which #{Harmless.name} goes before so that a document's text " \
              "cannot end the marks around it. This HTMseek does not go with this HTM: see lib/htmseek/memory/prompts.rb."
      end

      # @return [Array<Symbol>] the methods of Harmless that HTM has no more
      def lost(target) = Harmless.instance_methods(false).reject { target.instance_method(it).super_method }
    end
  end
end
