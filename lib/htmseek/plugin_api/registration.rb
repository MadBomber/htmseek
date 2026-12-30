# frozen_string_literal: true

module Htmseek
  # Tables that a plugin keeps in HTM's database
  #
  # prefix     - what their names begin with, without the last underscore: "authors"
  # migrations - Pathname of the folder with its migrations
  class Tables < Value.define(:prefix, :migrations)
    # What the core's own tables begin with
    RESERVED = "htmseek"

    # Of two prefixes where one begins with the other, both would own the longer one's tables
    def overlaps?(other)
      one, two = [ self, other ].map { "#{it.prefix.delete_suffix("_")}_" }
      one.start_with?(two) || two.start_with?(one)
    end

    # @return [Boolean] whether only the core may have it
    def reserved? = prefix.start_with?(RESERVED)

    # @return [Array<String>] what is not possible, in words
    def problems = prefix.match?(/\A[a-z][a-z0-9_]*\z/) ? [] : [ "The table prefix #{prefix.inspect} is not lower case letters, digits and _" ]
  end

  # An added ability over any collection
  Extension = Value.define(:name, :title)

  # What a class must have to be used as a source or an enricher
  module Hook
    module_function

    # @param klass [Class]
    # @param hook [Class] Source or Enricher
    # @return [Class] the class
    # @raise [PluginError] when it does not have all that the hook asks for
    def fitting(klass, hook)
      wanting = lacking(klass, hook)
      return klass if wanting.empty?

      raise PluginError, "#{klass} is no #{hook.name.split("::").last.downcase}, it lacks: #{wanting.join(", ")}"
    end

    # @param klass [Class]
    # @param hook [Class] Source or Enricher
    # @return [Array<String>] what it does not have
    def lacking(klass, hook)
      own, info = klass.singleton_class, hook::INFO
      [ *("< #{hook}" unless klass < hook),
        *hook::CLASS_METHODS.reject { own.method_defined?(it) }.map { ".#{it}" },
        *hook::INSTANCE_METHODS.reject { klass.method_defined?(it) }.map { "##{it}" },
        *(".about giving a #{info}" unless own.method_defined?(:about) && klass.about.is_a?(info)) ]
    end
  end

  # What Htmseek.register gives its block, to be told what the plugin brings.
  # Every call is optional and may be repeated.
  class Registration
    # @return [Hash{Symbol => Array}] all that was given
    attr_reader :given

    def initialize
      @given = Hash.new { |given, kind| given[kind] = [] }
    end

    # @param source [Class] a subclass of Source
    # @raise [PluginError] when it does not do what a source must
    def source(source) = add(:sources, Hook.fitting(source, Source))

    # @param enricher [Class] a subclass of Enricher
    # @raise [PluginError] when it does not do what an enricher must
    def enricher(enricher) = add(:enrichers, Hook.fitting(enricher, Enricher))

    # @param domain [Domain]
    def domain(domain) = add(:domains, domain)

    # @param theme [Theme]
    def theme(theme) = add(:themes, theme)

    # @param facets [Array<Facet>] what its sources' documents carry; of a plugin without sources, what any document has
    def facets(*facets) = add(:facets, *facets.flatten)

    # @param views [Array<View>]
    def views(*views) = add(:views, *views.flatten)

    # @param vocabularies [Array<Vocabulary>] whose terms its sources bring themselves
    def vocabularies(*vocabularies) = add(:vocabularies, *vocabularies.flatten)

    # @param file [String, Pathname] a settings file
    # @raise [PluginError] when it is not one
    def settings(file) = add(:sections, Section.load(file))

    # @param folder [String, Pathname] what is served from the root of the site
    def assets(folder) = add(:assets, Pathname(folder))

    # @param name [String]
    # @param title [String]
    def extension(name, title:) = add(:extensions, Extension.new(name:, title:))

    # @param prefix [String]
    # @param migrations [String, Pathname]
    def tables(prefix:, migrations:) = add(:tables, Tables.new(prefix:, migrations: Pathname(migrations)))

    # @param engine [Class] the plugin's Rails::Engine
    def engine(engine) = add(:engines, engine)

    # @param plugins [Array<String, Symbol>] the plugins that this one does not work without, by the name they
    #   register under, with htmseek- or without: "biomedical". HTMseek does not start when one is not installed
    def needs(*plugins) = add(:needs, *plugins.flatten.map { it.to_s.delete_prefix("htmseek-") }).tap { given[:needs].uniq! }

    private

    def add(kind, *things)
      given[kind].concat(things)
      self
    end
  end
end
