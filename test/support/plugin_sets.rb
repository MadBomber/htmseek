# The sets of plugins that the suite runs with, one after the other: each real source as the only
# real plugin, beside the made-up ones that the core's tests need, and with the plugins that it
# declares it needs (plugin.needs in its registration; nothing is listed here). So a source that
# only works beside a plugin it does not declare, or a test of the core that needs a real one,
# fails in its set.
#
#   bin/rails htmseek:test:sources                       # every set in turn (lib/tasks/core.rake)
#   bin/rails htmseek:test:source[web]                   # one
#   bin/rails htmseek:test:source[web,../htmseek-web]    # one, with the source from that folder and not as it is installed
#   bin/rails htmseek:test:plugin[../htmseek-web]        # the own tests of the plugin in that folder, and no others
#   bin/rails htmseek:test:gems                          # the own tests of every plugin that is a gem of the bundle, as it is locked
#   bin/rails htmseek:test:installed[../htmseek-biomedical]  # the application's tests of the plugin in that folder as it is installed, and its rules for a plugin's files
#
# A plugin is a gem, which brings its tests in its folder test/, or a folder of plugins/, with its own
# tests in test/plugins/<name>; all that come with HTMseek are gems. The tests of the application with it installed are in
# test/plugins/installed/<name> for both.
#
# A plugin that is no source (authors, biomedical) has no set: it is tested with all of them. From a folder of its
# own, htmseek:test:installed does that for the tests in test/plugins/installed/<name>.
module PluginSets
  FAKES = "test/fixtures/plugins".freeze

  # The real sources: each has a set
  SOURCES = %w[pubmed web files obsidian].freeze

  # The application's rules for the files of every plugin: no colour written out, nothing lit up, nothing of a search
  # kept in the browser, no query without its namespace. They read the plugins wherever they are (PluginCode), and a
  # plugin that a task takes from a folder is read from there: so a set and htmseek:test:installed run them too
  RULES = %w[test/htmseek/colour_literals_test.rb test/htmseek/focus_test.rb test/htmseek/raw_queries_test.rb test/plugins/focus_test.rb].freeze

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

  # @param name [String] the short name of a plugin
  # @param root [String, Pathname] the checkout
  # @return [String] how HTMSEEK_PLUGINS names it: its folder in plugins/ when it has one, and else its gem
  def place(name, root: Dir.pwd) = File.directory?(File.join(root.to_s, "plugins", name)) ? "plugins/#{name}" : "htmseek-#{name}"

  # @param from [String, Pathname, nil] a folder to take the source itself from, and not as it is installed
  # @param root [String, Pathname] the checkout
  # @return [String] for HTMSEEK_PLUGINS: the made-up plugins and each plugin of the set
  def folders(source, from: nil, root: Dir.pwd, **)
    [ FAKES, *plugins(source, **).map { from && it == source.to_s ? from.to_s : place(it, root:) } ].join(File::PATH_SEPARATOR)
  end

  # @param from [String, Pathname, nil] the folder that was asked for
  # @param root [String, Pathname] the checkout
  # @param gems [Hash{String => Pathname}] the plugins that are gems, see Htmseek::Plugins.gems
  # @return [Pathname, nil] the folder of a source that brings its own tests: the one asked for, or that of its gem;
  #   nil for a folder of plugins/, whose tests are in test/plugins
  def home(source, from: nil, root: Dir.pwd, gems: Htmseek::Plugins.gems)
    return Pathname(from).expand_path(root.to_s) if from

    gems["htmseek-#{known(source)}"] unless place(source.to_s, root:).start_with?("plugins/")
  end

  # @param home [String, Pathname, nil] the folder of a plugin that is a gem
  # @return [Array<String>] the tests that it brings, from the root of the disk
  def brought(home) = home ? Dir.glob(File.join(home.to_s, "test/**/*_test.rb")).sort : []

  # @param root [String, Pathname] the checkout
  # @param home [String, Pathname, nil] see home
  # @return [Array<String>] the tests of the source itself: those of the application with it installed
  #   (test/plugins/installed/<source>), from the root of the checkout, and its own, which name nothing of the core that
  #   is not public: test/plugins/<source> for a folder of plugins/, and what a gem brings
  def own(source, root: Dir.pwd, home: nil)
    here = Dir.glob("test/plugins/#{known(source)}/**/*_test.rb", base: root.to_s).sort
    ours = with_htmseek(home).empty? ? installed(source, root:) : []
    ours + here + brought(home)
  end

  # The tests of the application with a source installed (test/plugins/installed/<source>) are always there, so
  # that there are some says nothing about the gem: a gemspec that leaves test/ out would pass unnoticed.
  #
  # @param own [Array<String>] see own
  # @param home [String, Pathname, nil] see home
  # @return [String, nil] why the set cannot be run; nil when it has tests of its own
  def empty(source, own:, home:)
    return "The set #{source} has no tests of its own, neither in test/plugins nor in its gem: nothing was run." if own.empty?

    "The set #{source} has no tests of its own: its gem in #{home} brought none in test/ (its gemspec may leave them out). Nothing was run." if home && brought(home).empty?
  end

  # @param ended [Array<Array(String, String)>] the short name of each plugin that is a gem, and how its own tests ended
  # @return [String] the one line that counts them all
  def gems_line(ended)
    "Plugin gems: #{ended.empty? ? "none is in the bundle, NO TEST WAS RUN" : ended.map { it.join(" ") }.join(" + ")}"
  end

  # @param folder [String, Pathname] of a plugin
  # @return [String, nil] its short name, by its entry file; nil for a folder that is no plugin
  def named(folder) = Dir.glob(File.join(folder.to_s, "lib/htmseek-*.rb")).first&.then { File.basename(it, ".rb").delete_prefix("htmseek-") }

  # What a gem needs is what its gemspec depends on: of a plugin in a folder of its own no registration is known here
  #
  # @param spec [Gem::Specification, nil]
  # @param specs [Hash{String => Gem::Specification}] the gems of the bundle, by name
  # @return [Array<String>] the gems that are plugins and that it does not work without, what a needed one needs before it
  def needed(spec, specs: Gem.loaded_specs)
    names = spec ? spec.runtime_dependencies.map(&:name).grep(Htmseek::Plugins::GEM) : []
    names.flat_map { [ *needed(specs[it], specs:), it ] }.uniq
  end

  # @param folder [String, Pathname] of a plugin with a gemspec
  # @return [String] for HTMSEEK_PLUGINS: the made-up plugins, the gems that the folder's gemspec depends on, and the folder
  def beside(folder, **)
    spec = Dir.glob(File.join(folder.to_s, "*.gemspec")).first&.then { Gem::Specification.load(it) }
    [ FAKES, *needed(spec, **), folder.to_s ].join(File::PATH_SEPARATOR)
  end

  # @param home [String, Pathname, nil] the folder of a plugin that is a gem
  # @return [Array<String>] those it brings for HTMseek with it installed (Htmseek::Contracts::Installed), from the root of the disk
  def with_htmseek(home) = home ? Dir.glob(File.join(home.to_s, "test/installed/**/*_test.rb")).sort : []

  # @param name [String] the short name of a plugin
  # @param home [String, Pathname] its folder
  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the tests of HTMseek with it installed: those it brings, and else those of the application
  def as_installed(name, home:, root: Dir.pwd) = with_htmseek(home).then { it.empty? ? installed(name, root:) : it }

  # @param name [String] the short name of a plugin
  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the application's tests of it as it is installed, from the root of the checkout
  def installed(name, root: Dir.pwd) = Dir.glob("test/plugins/installed/#{name}/**/*_test.rb", base: root.to_s).sort

  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the rules that are there, see RULES
  def rules(root: Dir.pwd) = RULES.select { File.exist?(File.join(root.to_s, it)) }

  # @param folder [String, Pathname] of a plugin
  # @return [String] for HTMSEEK_PLUGINS: what the whole suite runs with, all that comes with HTMseek and the made-up
  #   plugins, and the folder, whose plugin is taken in the place of the gem of its name
  def among(folder) = [ Htmseek::Plugins::FOLDER, FAKES, folder.to_s ].join(File::PATH_SEPARATOR)

  # @param root [String, Pathname] the checkout
  # @return [Array<String>] the tests of the core, as Core Alone chooses them: all but those of the real plugins
  def core(root: Dir.pwd) = Dir.glob("test/**/*_test.rb", base: root.to_s).reject { it.start_with?("test/plugins/") }.sort

  # @param root [String, Pathname] the checkout
  # @param before [String, nil] what RUBYLIB is
  # @return [String] for RUBYLIB: the application's lib folder, before what was there
  def library(root: Dir.pwd, before: ENV["RUBYLIB"]) = [ File.join(File.expand_path(root.to_s), "lib"), *before ].join(File::PATH_SEPARATOR)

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

  # @param output [String] of a run
  # @param success [Boolean] how its process ended
  # @return [String] how it ended, and what it counted last
  def ended(output, success)
    said = counted(output) || "no test was run"
    said = "NO TEST WAS RUN: #{said}" if said.start_with?("0 runs")
    "#{passed?(output, success) ? "passed" : "FAILED"}, #{said}"
  end

  # @return [String] the one line that says how a set ended
  def line(source, output, success, **) = "Set #{source} (#{plugins(source, **).join(" + ")}): #{ended(output, success)}"
end
