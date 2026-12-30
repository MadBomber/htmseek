# frozen_string_literal: true

require "pathname"

# So that a plugin can require a part of HTMseek that is only loaded when it is asked for: "htmseek/http"
$LOAD_PATH.push(File.expand_path("..", __dir__)).uniq!

module Htmseek
  # Finds and loads the plugins. A plugin is a folder with a file
  # lib/htmseek-<name>.rb, which registers it.
  module Plugins
    APP_ROOT = Pathname(__dir__).join("../..").expand_path

    module_function

    # @param value [String] folders that hold plugins, or that are one, joined with File::PATH_SEPARATOR; empty for none
    # @param root [String, Pathname] what relative ones start from
    # @return [Array<Pathname>]
    def paths(value = ENV.fetch("HTMSEEK_PLUGINS", "plugins"), root: APP_ROOT)
      value.split(File::PATH_SEPARATOR).reject(&:empty?).map { Pathname(it).expand_path(root) }.uniq
    end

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

    # @param paths [Array<Pathname>] each a folder of plugins, or the folder of one plugin: plugins/web alone is a set of one
    # @return [Array<Pathname>] the entry file of every plugin in them, sorted
    def entries(paths) = paths.flat_map { it.glob("{*/,}lib/htmseek-*.rb") }.uniq.sort

    # @param gem [String] the plugin that cannot be without the other: "htmseek-pubmed"
    # @param need [String] the short name of the other: "biomedical"
    # @return [String] what is wrong, and what to do
    def lacking(gem, need)
      "#{gem} needs the plugin #{need}, which is not installed. Install htmseek-#{need} where HTMSEEK_PLUGINS looks (plugins/ unless it is set), or take #{gem} out."
    end

    # The lib folder of every plugin is where Ruby looks for a library, as it is of a gem: a plugin
    # that is built on another requires it by its name, "htmseek/files", in whatever order they load.
    #
    # @param paths [Array<Pathname>]
    # @return [Array<Pathname>] what was loaded
    def load(paths)
      found = entries(paths)
      $LOAD_PATH.push(*found.map { it.dirname.to_s }).uniq!
      found.each { enter(it) }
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
