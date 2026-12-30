# frozen_string_literal: true

require "pathname"

# So that a plugin can require a part of HTMseek that is only loaded when it is asked for: "htmseek/http"
$LOAD_PATH.push(File.expand_path("..", __dir__)).uniq!

module Htmseek
  # Finds and loads the plugins. A plugin is a folder with a file
  # lib/htmseek-<name>.rb, which registers it. The folder is a gem of the bundle
  # (htmseek-web), or lies in a folder of plugins (plugins/).
  #
  # Bundler puts every gem of the Gemfile where Ruby looks for libraries, and requires none of the
  # plugins: they are in a group that Rails does not ask for. Which of them are loaded is decided
  # here, so HTMSEEK_PLUGINS can name any of them, or none.
  module Plugins
    APP_ROOT = Pathname(__dir__).join("../..").expand_path

    # The folder of the application for plugins that are no gems
    FOLDER = "plugins"

    # How a gem that is a plugin is named
    GEM = /\Ahtmseek-[a-z0-9_]+\z/

    module_function

    # @param specs [Enumerable<#name, #full_gem_path>] the gems that can be required; those of the bundle, with Bundler
    # @return [Hash{String => Pathname}] the name of each that is a plugin by its name => its folder, sorted
    def gems(specs = Gem.loaded_specs.values)
      specs.select { it.name.match?(GEM) }.sort_by(&:name).to_h { [ it.name, Pathname(it.full_gem_path) ] }
    end

    # @param gems [Hash{String => Pathname}] see gems
    # @return [String] what HTMSEEK_PLUGINS is when nobody sets it: the folder plugins/ and every plugin that is a gem
    def default(gems: self.gems) = [ FOLDER, *gems.keys ].join(File::PATH_SEPARATOR)

    # @param value [String] joined with File::PATH_SEPARATOR: folders that hold plugins, folders that are one, and
    #   names of gems that are one (htmseek-web); empty for none
    # @param root [String, Pathname] what relative folders start from
    # @param gems [Hash{String => Pathname}] see gems
    # @return [Array<Pathname>]
    def paths(value = nil, root: APP_ROOT, gems: self.gems)
      value ||= ENV.fetch("HTMSEEK_PLUGINS") { default(gems:) }
      value.split(File::PATH_SEPARATOR).reject(&:empty?).map { gems[it] || Pathname(it).expand_path(root) }.uniq
    end

    # @param paths [Array<Pathname>] as for entries
    # @return [Hash{String => Pathname}] the short name of every plugin in them => its folder: "web" => .../htmseek-web
    def homes(paths = self.paths) = entries(paths).to_h { [ it.basename(".rb").to_s.delete_prefix("htmseek-"), it.dirname.dirname ] }

    # @param name [String] short or full: "web", "htmseek-web"
    # @param paths [Array<Pathname>] as for entries
    # @return [Pathname, nil] the folder of that plugin; nil when it is not among them
    def home(name, paths = self.paths) = homes(paths)[name.to_s.delete_prefix("htmseek-")]

    # A folder or a file can be named through a link, and whether the file of
    # running code is depends on what loaded it. This is the name without one.
    #
    # @param path [String, Pathname] of a folder or a file; a relative one starts at the working directory
    # @return [Pathname] where it really is, behind every link; from the root as it was named when it is not there
    # @raise [TypeError, ArgumentError] for what is no path: nil, a ~user that is not known, a NUL byte
    def real(path)
      named = Pathname(path).expand_path
      named.realpath
    rescue SystemCallError
      named
    end

    # @param paths [Array<Pathname>] each a folder of plugins, or the folder of one plugin: plugins/files alone is a set of one
    # @return [Array<Pathname>] the entry file of every plugin in them, sorted
    def entries(paths) = paths.flat_map { it.glob("{*/,}lib/htmseek-*.rb") }.uniq.sort

    # @param gem [String] the plugin that cannot be without the other: "htmseek-pubmed"
    # @param need [String] the short name of the other: "biomedical"
    # @return [String] what is wrong, and what to do
    def lacking(gem, need)
      "#{gem} needs the plugin #{need}, which is not installed. Install htmseek-#{need} (docs/managing/plugins.md says how), or take #{gem} out."
    end

    # The lib folder of every plugin is where Ruby looks for a library, as it is of a gem: a plugin
    # that is built on another requires it by its name, "htmseek/files", in whatever order they load.
    # The lib folder of a gem that is not among them is taken away from there: a plugin that was left
    # out cannot be required by another, and a folder that is named is not mixed with the gem of its name.
    #
    # @param paths [Array<Pathname>]
    # @param gems [Hash{String => Pathname}] see gems
    # @return [Array<Pathname>] what was loaded
    def load(paths, gems: self.gems)
      found = entries(paths)
      $LOAD_PATH.replace($LOAD_PATH - left_out(found, gems))
      $LOAD_PATH.push(*found.map { it.dirname.to_s }).uniq!
      found.each { enter(it) }
    end

    # @param found [Array<Pathname>] the entry files that are loaded
    # @param gems [Hash{String => Pathname}] see gems
    # @return [Array<String>] the lib folders of the gems that none of them is in, as Ruby has them and where they really are
    def left_out(found, gems)
      kept = found.map { real(it.dirname) }
      gems.values.map { it.join("lib") }.reject { kept.include?(real(it)) }.flat_map { [ it.to_s, real(it).to_s ] }.uniq
    end

    # @param entry [Pathname] the entry file of a plugin
    # @return [Boolean] as require says
    # @raise [PluginError] when it requires the library of a plugin that is not installed
    # @raise [LoadError] for any other library that is not there
    def enter(entry)
      require entry.to_s
    rescue LoadError => e
      need = e.path.to_s[%r{\Ahtmseek/(\w+)\z}, 1] or raise
      raise PluginError, lacking(entry.basename(".rb").to_s, need)
    end
  end
end
