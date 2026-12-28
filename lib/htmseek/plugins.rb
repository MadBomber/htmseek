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

    # @param value [String] folders that hold plugins, joined with File::PATH_SEPARATOR; empty for none
    # @param root [String, Pathname] what relative ones start from
    # @return [Array<Pathname>]
    def paths(value = ENV.fetch("HTMSEEK_PLUGINS", "plugins"), root: APP_ROOT)
      value.split(File::PATH_SEPARATOR).reject(&:empty?).map { Pathname(it).expand_path(root) }.uniq
    end

    # @param paths [Array<Pathname>]
    # @return [Array<Pathname>] the entry file of every plugin in them, sorted
    def entries(paths) = paths.flat_map { it.glob("*/lib/htmseek-*.rb") }.sort

    # @param paths [Array<Pathname>]
    # @return [Array<Pathname>] what was loaded
    def load(paths) = entries(paths).each { require it.to_s }
  end
end
