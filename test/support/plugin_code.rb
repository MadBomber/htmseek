# frozen_string_literal: true

# The files of the real plugins, wherever each one is. The rules that the application has for its own files hold
# for theirs too (no colour written out, nothing lit up, no query without its namespace, nothing of a search kept
# in the browser), and a plugin that is a gem is in no folder of the application.
#
# They are read whatever HTMSEEK_PLUGINS leaves out: the rules are about what comes with HTMseek. One thing it
# does change: a plugin that is taken from a folder in the place of its gem, as htmseek:test:installed and
# htmseek:test:source do with a checkout, is read from that folder. So a change of a gem is held to the rules
# before the lock names it.
module PluginCode
  # Made-up colours, queries and scripts are what the tests of a plugin are made of
  TESTS = %r{\A(?:plugins/)?[^/]+/test/}

  module_function

  # @param gems [Hash{String => Pathname}] the plugins that are gems of the bundle, see Htmseek::Plugins.gems
  # @param homes [Hash{String => Pathname}] where each plugin of this process is taken from, by its short name
  # @param root [Pathname] the checkout
  # @return [Hash{String => Pathname}] what each real plugin is called here => its folder: "plugins/<name>" for
  #   a folder of plugins/, and else the name of its gem, which does not change with its revision, also for a plugin that
  #   is loaded from a folder elsewhere and is no gem of the bundle
  def folders(gems: Htmseek::Plugins.gems, homes: Htmseek::Plugins.homes, root: Rails.root)
    kept = root.join(Htmseek::Plugins::FOLDER).glob("*/").sort.to_h { [ "#{Htmseek::Plugins::FOLDER}/#{it.basename}", it.cleanpath ] }
    elsewhere = homes.select { |_, home| standing_in(home, root) }.transform_keys { "htmseek-#{it}" }
    kept.merge(gems, elsewhere)
  end

  # @param home [Pathname, nil] where a plugin of this process is taken from
  # @return [Pathname, nil] that folder when it is outside the checkout: a checkout of the gem, or the gem itself.
  #   The made-up plugins of the tests are inside, and one of them may have the name of a real one
  def standing_in(home, root) = home.nil? || home.expand_path.to_s.start_with?("#{root.expand_path}/") ? nil : home

  # Every folder of a plugin is read but its tests: what it ships may be in a folder of any name, as plugin.assets may name one
  #
  # @param pattern [String] what to read of each plugin, from its folder: "**/*.js"
  # @return [Hash{String => Pathname}] "<what the plugin is called>/<the file in it>" => the file, sorted
  def files(pattern, **)
    folders(**).flat_map { |name, folder| folder.glob(pattern).sort.map { [ "#{name}/#{it.relative_path_from(folder)}", it ] } }.to_h.reject { |path, _| path.match?(TESTS) }
  end
end
