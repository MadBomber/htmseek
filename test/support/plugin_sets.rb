# The sets of plugins that the suite runs with, one after the other: each real source as the only
# real plugin, beside the made-up ones that the core's tests need, and with the plugins that it
# declares it needs (plugin.needs in its registration; nothing is listed here). So a source that
# only works beside a plugin it does not declare, or a test of the core that needs a real one,
# fails in its set.
#
#   bin/rails htmseek:test:sources        # every set in turn (lib/tasks/core.rake)
#   bin/rails htmseek:test:source[web]    # one
#
# A plugin that is no source (authors, biomedical) has no set: it is tested with all of them.
module PluginSets
  FAKES = "test/fixtures/plugins".freeze

  # The real sources: each has a set
  SOURCES = %w[pubmed web files obsidian].freeze

  RESULT = /^\d+ runs, \d+ assertions, \d+ failures, \d+ errors, \d+ skips\b.*$/

  class Unknown < ArgumentError; end

  module_function

  # @param source [String, Symbol] the name of a set
  # @return [String] the same
  # @raise [Unknown]
  def known(source)
    SOURCES.include?(source.to_s) ? source.to_s : raise(Unknown, "There is no set #{source.inspect}. The sets are #{SOURCES.join(", ")}.")
  end

  # @param source [String] the name of a set
  # @param registry [Htmseek::Registry] where the source says what it needs: that of this process, with all of plugins/
  # @return [Array<String>] the plugins of the set: all that the source needs, what a needed one needs before it, then the source
  # @raise [Unknown] also for a source that is not installed in this process
  def plugins(source, registry: Htmseek.registry)
    name = known(source)
    registry.plugin(name) or raise Unknown, "htmseek-#{name} is not installed here, so what it needs is not known. Run the task without HTMSEEK_PLUGINS."
    [ *registry.needs_of(name).reverse, name ]
  end

  # @return [String] for HTMSEEK_PLUGINS: the made-up plugins and the folder of each plugin of the set
  def folders(source, **) = [ FAKES, *plugins(source, **).map { "plugins/#{it}" } ].join(File::PATH_SEPARATOR)

  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the tests of the source itself, from the root: its own, which name nothing of the core that
  #   is not public (test/plugins/<source>), and those of the application with it installed (test/plugins/installed/<source>)
  def own(source, root: Dir.pwd) = Dir.glob("test/plugins/{,installed/}#{known(source)}/**/*_test.rb", base: root.to_s).sort

  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the tests of the core, as Core Alone chooses them: all but those of the real plugins
  def core(root: Dir.pwd) = Dir.glob("test/**/*_test.rb", base: root.to_s).reject { it.start_with?("test/plugins/") }.sort

  # @param output [String] of a run
  # @return [String, nil] the last line that counts its tests; nil when it has none
  def counted(output) = output.scan(RESULT).last

  # @param output [String] of a run
  # @param success [Boolean] how its process ended
  # @return [Boolean] whether tests ran and none failed. A run of no test is no success
  def passed?(output, success)
    runs, _, failures, errors = counted(output).to_s.scan(/\d+/).map(&:to_i)
    success && runs.to_i.positive? && failures.zero? && errors.zero?
  end

  # @return [String] the one line that says how a set ended
  def line(source, output, success, **)
    said = counted(output) || "no test was run"
    said = "NO TEST WAS RUN: #{said}" if said.start_with?("0 runs")
    "Set #{source} (#{plugins(source, **).join(" + ")}): #{passed?(output, success) ? "passed" : "FAILED"}, #{said}"
  end
end
