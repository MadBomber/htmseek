# frozen_string_literal: true

require "yaml"

module Htmseek
  # The settings of one plugin, as its config/settings.yml defines them
  #
  # name  - "pubmed"; of a source plugin the kind of its source
  # group - the heading on the Settings page, one of GROUPS
  # keys  - Array of Setting
  class Section < Value.define(:name, :title, :group, :keys)
    GROUPS  = %w[Core Sources Domains Extensions].freeze
    FIELDS  = %w[section title group keys].freeze
    OPTIONS = (Setting.members - %i[key]).map(&:to_s).freeze

    # What one reading of any source may take. The rest waits for the next one
    BUDGET = [
      Setting.new(key: "reading_minutes", type: "integer", default: 60, min: 1, max: 1440, per_source: true,
                  help: "Minutes one reading fetches documents. What is left then comes with the next reading."),
      Setting.new(key: "reading_megabytes", type: "integer", default: 100, min: 1, max: 10_000, per_source: true,
                  help: "Megabytes of text one reading fetches, as all of it is held in memory. What is left then comes with the next reading."),
      Setting.new(key: "relook_limit", type: "integer", default: 500, min: 1, max: 100_000, per_source: true,
                  help: "Known documents one reading fetches again although the source cannot say whether they changed, those first that were looked at longest ago. What the source says has changed is always fetched.")
    ].freeze

    # @param file [String, Pathname]
    # @return [Section]
    # @raise [PluginError] naming the file and everything that is wrong in it
    def self.load(file)
      from(YAML.safe_load_file(file))
    rescue SystemCallError, Psych::Exception, PluginError => e
      raise PluginError, "Settings file #{file}: #{e.message}"
    end

    # @param data [Hash] the parsed file
    # @return [Section]
    # @raise [PluginError]
    def self.from(data)
      wrong = shape_problems(data)
      raise PluginError, wrong.join("; ") if wrong.any?

      keys = data["keys"].map { |key, options| Setting.new(key:, **options.transform_keys(&:to_sym)) }
      new(name: data["section"], title: data["title"], group: data["group"], keys:).tap(&:check!)
    end

    # @param data [Object] the parsed file
    # @return [Array<String>] what keeps it from being read, in words
    def self.shape_problems(data)
      given = data.is_a?(Hash) ? data.keys : []
      return [ "it does not say section, title, group and keys" ] if (FIELDS - given).any?

      (given - FIELDS).map { "unknown field #{it}" } + key_problems(data["keys"])
    end

    # @param keys [Object] what the file has under keys
    # @return [Array<String>]
    def self.key_problems(keys)
      return [ "keys is not a list of settings with their options" ] unless keys.is_a?(Hash) && keys.values.all?(Hash)

      keys.flat_map { |key, options| option_problems(key, options.keys) }
    end

    # @param key [String]
    # @param given [Array<String>] the names of its options
    # @return [Array<String>]
    def self.option_problems(key, given)
      (given - OPTIONS).map { "#{key} has the unknown option #{it}" } + (%w[type default] - given).map { "#{key} has no #{it}" }
    end

    # The section of a source, with the settings that the core gives to each
    #
    # @param info [SourceInfo]
    # @param section [Section, nil] what the plugin defined for it
    # @return [Section]
    def self.for_source(info, section = nil)
      section ||= new(name: info.kind, title: info.title, group: "Sources", keys: [])
      section.with(keys: section.keys + policies(info) + BUDGET)
    end

    # @param info [SourceInfo]
    # @return [Array<Setting>] when_changed and when_deleted
    def self.policies(info)
      { "when_changed" => "What happens to the stored text when a document has changed. Applies from the next reading.",
        "when_deleted" => "What happens to a stored document that is gone from its source. Applies from the next reading." }.map do |key, help|
        policy = key.to_sym
        Setting.new(key:, type: "choice", choices: SourceInfo::CHOICES.fetch(policy), default: info.public_send(policy), help:, per_source: true)
      end
    end
    private_class_method :policies

    # @param key [String]
    # @return [Setting, nil]
    def setting(key) = keys.find { it.key == key }

    # @return [Array<String>] the settings that a plugin defines although the core adds them
    def repeats
      keys.map(&:key).tally.filter_map { |key, times| "The setting #{key.inspect} of #{name} is added by the core" if times > 1 }
    end

    # @return [Array<String>] what is wrong with the definitions, in words
    def problems
      [ *("section and title must be texts" unless [ name, title ].all?(String)),
        *("group must be one of #{GROUPS.join(", ")}" unless GROUPS.include?(group)),
        *keys.flat_map(&:problems) ]
    end

    # @return [void]
    # @raise [PluginError]
    def check!
      wrong = problems
      raise PluginError, wrong.join("; ") if wrong.any?
    end
  end
end
