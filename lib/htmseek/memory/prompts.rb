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

      module_function

      # Sets HTM's prompts for HTMseek. Asked once, when the application starts; asking again changes nothing.
      #
      # @param config [HTM::Config]
      # @return [void]
      def guard(config = HTM.config)
        ALL.each { it.guard(config) }
        # No text, name or fact that was stored can write one of the marks. What is stored stays as it came
        config.prompt_text_filter = Material.method(:harmless)
      end
    end
  end
end
