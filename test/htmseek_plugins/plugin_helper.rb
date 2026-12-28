# frozen_string_literal: true

# For the tests of the plugin API. They need neither Rails nor a database, and
# run by themselves: bundle exec ruby test/htmseek_plugins/registry_test.rb.
# Those in domains_test.rb need HTM, and load the application.
require "minitest/autorun"
require "tmpdir"
require_relative "../../lib/htmseek/contracts"

module PluginFixtures
  FOLDER = Pathname(__dir__).join("../fixtures/plugins").expand_path
  Htmseek::Plugins.load([ FOLDER ])

  # What is wrong with a gem's registrations, tried in a registry of their own
  #
  # @param plugins [Hash{String => Proc}] gem => the block of its registration
  # @return [Htmseek::Registry]
  def registry(**plugins)
    plugins.each_with_object(Htmseek::Registry.new) { |(gem, block), registry| registry.register(gem.to_s, title: gem.to_s.capitalize, &block) }
  end

  # @return [String] what check! says
  def refusal(**plugins) = assert_raises(Htmseek::PluginError) { registry(**plugins).check! }.message

  # @return [Class] a source of that kind which lists nothing
  def source_class(kind, title: kind.capitalize, **about)
    Class.new(Htmseek::Source) do
      define_singleton_method(:about) { Htmseek::SourceInfo.new(kind:, title:, description: "A test", noun: "tests", where_label: "Where", **about) }
      def self.check(_where) = []
      def list = Htmseek::Listing.new(entries: [], complete: true)
      def fetch(_entry) = raise(Htmseek::Gone)
    end
  end

  # @return [Class] an enricher with those needs
  def enricher_class(name, **needs)
    Class.new(Htmseek::Enricher) do
      define_singleton_method(:about) { Htmseek::EnricherInfo.new(name:, title: name.capitalize, description: "A test", **needs) }
      def call(_stored_list) = {}
    end
  end

  def domain(name = "sea", places: [ 1, 2 ], **)
    kinds = places.each_with_index.map { |place, i| Htmseek::EntityKind.new(type: "kind#{i}", label: "Kind", plural: "Kinds", place:) }
    Htmseek::Domain.new(name:, title: name.capitalize, profiles: [ name ], kinds:, **)
  end

  def facet(key, type = :text, **) = Htmseek::Facet.new(key:, label: key.capitalize, type:, **)

  def view(id, slot: :drawer, **) = Htmseek::View.new(id:, slot:, title: id, script: "/x.js", **)

  # @yield [String] the path of a file with that text
  def file_with(text, name: "settings.yml")
    Dir.mktmpdir { |folder| yield File.join(folder, name).tap { File.write(it, text) } }
  end
end
