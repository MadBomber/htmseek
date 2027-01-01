# frozen_string_literal: true

require "did_you_mean"
require "pathname"
require_relative "version"

# So that a plugin can require a part of HTMseek that is only loaded when it is asked for: "htmseek/http"
$LOAD_PATH.push(File.expand_path("..", __dir__)).uniq!

module Htmseek
  # Finds and loads the plugins. A plugin is a folder with a file
  # lib/htmseek-<name>.rb, which registers it. The folder is a gem of the bundle
  # (htmseek-web), or lies in a folder of plugins (plugins/).
  #
  # Bundler puts every gem of the Gemfile where Ruby looks for libraries, and requires none of the
  # plugins: they are in a group that Rails does not ask for. Which of them are loaded is decided
  # here, by HTMSEEK_PLUGINS, whose words are joined with File::PATH_SEPARATOR:
  #
  #   plugins        all that comes with HTMseek: the folder plugins/ and every gem of the bundle that is a
  #                  plugin. It is the whole value when nobody sets one, so a value that was written when all
  #                  plugins were folders, "plugins:/home/me/mine", means what it meant
  #   htmseek-web    that gem of the bundle
  #   a folder       that holds plugins, or that is one. It has to be there
  #   -web           without that plugin, wherever it would come from
  #
  # A word that is none of these stops the start. Of two plugins with one name, the one in a folder is
  # taken and the gem of the bundle is not: a checkout takes the place of what is installed.
  #
  # A plugin is made for one HTMseek and has its first two numbers: a gem of the bundle that has others
  # stops the start too. A folder has no version that could be read without running it, and is not judged.
  module Plugins
    APP_ROOT = Pathname(__dir__).join("../..").expand_path

    # The folder of the application for plugins that are no gems, and the word for all that comes with HTMseek
    FOLDER = "plugins"

    # How a gem that is a plugin is named
    GEM = /\Ahtmseek-[a-z0-9_]+\z/

    # The word of HTMSEEK_PLUGINS that leaves a plugin out begins with it
    WITHOUT = "-"

    module_function

    # @param specs [Enumerable<#name, #full_gem_path>] the gems that can be required; those of the bundle, with Bundler
    # @return [Hash{String => Pathname}] the name of each that is a plugin by its name => its folder, sorted
    def gems(specs = Gem.loaded_specs.values)
      specs.select { it.name.match?(GEM) }.sort_by(&:name).to_h { [ it.name, Pathname(it.full_gem_path) ] }
    end

    # @param dependencies [Enumerable<#name>, nil] what the Gemfile names, in every group; nil for those of this bundle
    # @return [Array<String>] the names of those that are plugins, also of a group that Bundler was told to leave out; sorted
    def declared(dependencies = nil) = (dependencies || bundled).map(&:name).grep(GEM).uniq.sort

    # @return [Array<Bundler::Dependency>] what the Gemfile of this process names; none without Bundler or without a Gemfile
    def bundled
      defined?(Bundler) ? Bundler.definition.dependencies : []
    rescue Bundler::GemfileNotFound
      []
    end

    # @param value [String, nil] as HTMSEEK_PLUGINS; nil for what the environment says, which is "plugins" when it says nothing
    # @return [Array<String>] its words
    def words(value = nil) = (value || ENV.fetch("HTMSEEK_PLUGINS", FOLDER)).split(File::PATH_SEPARATOR).reject(&:empty?)

    # @param name [String, Pathname] of a plugin, of its gem, or its entry file: "web", "htmseek-web", lib/htmseek-web.rb
    # @return [String] its short name: "web"
    def short(name) = File.basename(name.to_s, ".rb").delete_prefix("htmseek-")

    # @param value [String, nil] see words
    # @return [Array<String>] the short names of the plugins that it leaves out
    def without(value = nil) = words(value).select { it.start_with?(WITHOUT) }.map { short(it.delete_prefix(WITHOUT)) }

    # @param value [String, nil] see words; empty for none
    # @param root [String, Pathname] what relative folders start from
    # @param gems [Hash{String => Pathname}] see gems
    # @return [Array<Pathname>] the folders it names: of plugins, or of one plugin
    # @raise [PluginError] for a word that is neither a gem of the bundle nor a folder that is there
    def paths(value = nil, root: APP_ROOT, gems: self.gems)
      named = words(value).reject { it.start_with?(WITHOUT) }
      wrong = named.reject { it == FOLDER || gems.key?(it) || Pathname(it).expand_path(root).directory? }
      raise PluginError, unknown(wrong, gems) if wrong.any?

      named.flat_map { it == FOLDER ? [ Pathname(FOLDER).expand_path(root), *gems.values ] : [ gems[it] || Pathname(it).expand_path(root) ] }.uniq
    end

    # @param wrong [Array<String>] words of HTMSEEK_PLUGINS
    # @param gems [Hash{String => Pathname}] see gems
    # @return [String] what is wrong, and what there is
    def unknown(wrong, gems)
      there = gems.empty? ? "no plugin is a gem of the bundle (BUNDLE_WITHOUT may leave the group plugins out)" : "the gems of the bundle that are plugins are #{gems.keys.join(", ")}"
      "HTMSEEK_PLUGINS names #{wrong.join(", ")}, which is neither a folder that is there nor a gem of the bundle: #{there}. Nothing was started."
    end

    # @param paths [Array<Pathname>] as for entries
    # @return [Hash{String => Pathname}] the short name of every plugin in them => its folder: "web" => .../htmseek-web
    def homes(paths = self.paths, without: self.without, **) = entries(paths, without:, **).to_h { [ short(it), it.dirname.dirname ] }

    # @param name [String] short or full: "web", "htmseek-web"
    # @param paths [Array<Pathname>] as for entries
    # @return [Pathname, nil] the folder of that plugin; nil when it is not among them
    def home(name, paths = self.paths, **) = homes(paths, **)[short(name)]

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

    # In the order of the plugins' names, whatever folders they are in: Bundler installs a gem where it likes,
    # and the order of loading is that of the registry, of the facets and views, and of what the pages are kept by.
    #
    # @param paths [Array<Pathname>] each a folder of plugins, or the folder of one plugin: a checkout of htmseek-files alone is a set of one
    # @param without [Array<String>] the short names of plugins to leave out
    # @param gems [Hash{String => Pathname}] see gems: one of these gives way to a folder with a plugin of its name
    # @return [Array<Pathname>] the entry file of every plugin in them, sorted by the name of the plugin
    def entries(paths, without: [], gems: self.gems)
      found = paths.flat_map { it.glob("{*/,}lib/htmseek-*.rb") }.uniq.reject { without.include?(short(it)) }
      found.group_by { short(it) }.sort.flat_map { |_, same| preferred(same, gems).sort }
    end

    # @param same [Array<Pathname>] the entry files of the plugins of one name
    # @param gems [Hash{String => Pathname}] see gems
    # @return [Array<Pathname>] those that are not in a gem of the bundle, if there is any; else all
    def preferred(same, gems)
      inside = gems.values.map { real(it.join("lib")) }
      same.reject { inside.include?(real(it.dirname)) }.then { it.empty? ? same : it }
    end

    # @param without [Array<String>] the short names that HTMSEEK_PLUGINS leaves out
    # @param paths [Array<Pathname>] where they were looked for
    # @return [String, nil] what is wrong when one of them is no plugin there, such as a name that was mistyped
    def nobody(without, paths)
      there = entries(paths, without: []).map { short(it) }
      wrong = without - there
      "HTMSEEK_PLUGINS leaves out #{wrong.join(", ")}, and there is no such plugin: there are #{there.join(", ")}. Nothing was started." if wrong.any?
    end

    # @param specs [Enumerable<#name, #version>] see gems
    # @return [Hash{String => String}] the name of each gem that is a plugin => its version, sorted
    def versions(specs = Gem.loaded_specs.values)
      specs.select { it.name.match?(GEM) }.sort_by(&:name).to_h { [ it.name, it.version.to_s ] }
    end

    # The third number is free on both sides, and so is what follows it.
    #
    # @param plugin [String] the version of a plugin: "0.4.2"
    # @param ours [String] that of HTMseek
    # @return [Boolean] whether the plugin is made for this HTMseek: both have the same first two numbers
    def fits?(plugin, ours) = minor(plugin) == minor(ours)

    # @param version [String] "0.4.2", "0.4.0.pre", "1"
    # @return [Array(Integer, Integer)] its first two numbers; one that is left out is 0
    def minor(version) = version.to_s.split(".").first(2).then { [ it[0].to_i, it[1].to_i ] }

    # @param found [Array<Pathname>] the entry files that are to be loaded
    # @param gems [Hash{String => Pathname}] see gems
    # @param versions [Hash{String => String}] see versions
    # @param ours [String] the version of HTMseek
    # @return [Hash{String => String}] each gem that one of them is in and that is of another HTMseek => its version
    def misfits(found, gems: self.gems, versions: self.versions, ours: VERSION)
      inside = found.map { real(it.dirname) }
      gems.select { |name, home| inside.include?(real(home.join("lib"))) && versions[name] && !fits?(versions[name], ours) }
          .to_h { |name, _| [ name, versions[name] ] }
    end

    # @param gem [String] "htmseek-web"
    # @param version [String] its version
    # @param ours [String] that of HTMseek
    # @return [String] what is wrong, which way, and what to do about that way
    def misfit(gem, version, ours)
      old = older?(version, ours)
      "#{gem} is version #{version}, #{old ? "older" : "newer"} than this HTMseek, #{ours}: a plugin is made for one HTMseek and has its first two numbers, " \
        "#{Htmseek.line(ours)}. #{old ? behind(gem) : AHEAD} Nothing was started."
    end

    # What to do about a plugin that is newer than HTMseek: fetching it again would bring the same
    AHEAD = "Update HTMseek, or go back to the plugins that came with it: `git checkout Gemfile.lock && bundle install`."

    # @param gem [String] "htmseek-web"
    # @return [String] what to do about a plugin that is older than HTMseek
    def behind(gem) = "Get the one for this HTMseek with `bundle update #{gem}`."

    # @param plugin [String] the version of a plugin
    # @param ours [String] that of HTMseek
    # @return [Boolean] whether the first two numbers of the plugin are lower, as numbers: 0.9 is older than 0.10
    def older?(plugin, ours) = (minor(plugin) <=> minor(ours)).negative?

    # @param gem [String] the plugin that cannot be without the other: "htmseek-pubmed"
    # @param need [String] the short name of the other: "biomedical"
    # @return [String] what is wrong, and what to do
    def lacking(gem, need)
      "#{gem} needs the plugin #{need}, which is not installed. Install htmseek-#{need} (docs/managing/plugins.md says how), or take #{gem} out."
    end

    # @param root [Pathname] the application
    # @return [Array<String>] the parts of HTMseek that can be required as "htmseek/<part>", sorted
    def parts(root: APP_ROOT) = root.glob("lib/htmseek/*.rb").map { it.basename(".rb").to_s }.sort

    # @param name [String] what was asked for as "htmseek/<name>"
    # @return [String, nil] the part of HTMseek that it may be a misspelling of: "http" for "htpp"
    def meant(name, parts: self.parts) = DidYouMean::SpellChecker.new(dictionary: parts).correct(name).first

    # @param gem [String] the plugin that asked: "htmseek-pages"
    # @param name [String] what it asked for as "htmseek/<name>"
    # @param part [String] the part of HTMseek that is spelled nearly so
    # @return [String] what is wrong, and both things that it can be
    def misspelt(gem, name, part)
      "#{gem} requires \"htmseek/#{name}\", which is no part of HTMseek and of no plugin that is installed. Did it mean \"htmseek/#{part}\"? " \
        "If it is the library of a plugin, install htmseek-#{name} (docs/managing/plugins.md says how)."
    end

    # HTMseek's own lib folder is the first where Ruby looks: "htmseek/http" is its part, whatever plugin has a file of that name.
    #
    # @param found [Array<Pathname>] the entry files that are to be loaded
    # @return [Array<String>] what is wrong, a sentence for each plugin that has the name of a part of HTMseek
    def namesakes(found, parts: self.parts)
      (found.map { short(it) } & parts).map do |name|
        "htmseek-#{name} has the name of a part of HTMseek: \"htmseek/#{name}\" is that part, and the plugin's library would never be found. Give the plugin another name. Nothing was started."
      end
    end

    # The lib folder of every plugin is where Ruby looks for a library, as it is of a gem: a plugin
    # that is built on another requires it by its name, "htmseek/files", in whatever order they load.
    # The lib folder of a gem that is not among them is taken away from there: a plugin that was left
    # out cannot be required by another, and a folder that is named is not mixed with the gem of its name.
    #
    # @param paths [Array<Pathname>]
    # @param gems [Hash{String => Pathname}] see gems
    # @param without [Array<String>] the short names of plugins to leave out; the application gives those of HTMSEEK_PLUGINS
    # @param versions [Hash{String => String}] see versions
    # @param ours [String] the version of HTMseek
    # @return [Array<Pathname>] what was loaded
    # @raise [PluginError] when a plugin is left out that is not there, when one is a gem that is made for another HTMseek,
    #   or when one has the name of a part of HTMseek
    def load(paths, gems: self.gems, without: [], versions: self.versions, ours: VERSION)
      nobody(without, paths)&.then { raise PluginError, it }
      found = entries(paths, without:, gems:)
      wrong = misfits(found, gems:, versions:, ours:).map { |gem, version| misfit(gem, version, ours) } + namesakes(found)
      raise PluginError, wrong.join("\n") if wrong.any?
      $LOAD_PATH.replace($LOAD_PATH - left_out(found, gems))
      $LOAD_PATH.push(*found.map { it.dirname.to_s }).uniq!
      found.each { enter(it) }
      @loaded = (loaded + found).uniq
      found
    end

    # @return [Array<Pathname>] the entry files that were loaded in this process, by whatever calls
    def loaded = @loaded || []

    # The plugins that are in the bundle and do nothing: Bundler installed them, and HTMSEEK_PLUGINS did not let them in.
    # Their sources are not read and are shown as not installed, so the log and the pages say why.
    #
    # @param found [Array<Pathname>] the entry files that were loaded
    # @param gems [Hash{String => Pathname}] see gems
    # @param without [Array<String>] the short names that HTMSEEK_PLUGINS leaves out
    # @param declared [Array<String>] see declared
    # @return [Hash{String => String}] the short name of each => the reason, a sentence
    def idle(found = loaded, gems: self.gems, without: self.without, declared: self.declared)
      names = found.map { short(it) }
      (gems.keys | declared).reject { names.include?(short(it)) }.to_h { [ short(it), "#{it} #{reason(it, gems, without)} Its sources are not read." ] }
    end

    # A folder of plugins/ that is loaded in the place of a gem of the bundle. git passes over that folder, so a
    # copy that was left there would go unnoticed while the gem moves on. A folder that HTMSEEK_PLUGINS names is meant.
    #
    # @param found [Array<Pathname>] the entry files that were loaded
    # @param gems [Hash{String => Pathname}] see gems
    # @param root [Pathname] the application
    # @return [Hash{String => String}] the short name of each => what hides what, a sentence
    def hiding(found = loaded, gems: self.gems, root: APP_ROOT)
      kept = found.select { real(it).to_s.start_with?("#{real(root.join(FOLDER))}/") && gems.key?("htmseek-#{short(it)}") }
      kept.to_h { [ short(it), "#{it.dirname.dirname.relative_path_from(root)} is loaded, and not the gem htmseek-#{short(it)} of the bundle. Delete that folder if it was left over." ] }
    end

    # @param gem [String] the name of a plugin that is a gem and was not loaded
    # @param gems [Hash{String => Pathname}] see gems
    # @param without [Array<String>] the short names that HTMSEEK_PLUGINS leaves out
    # @return [String] why, to follow its name
    def reason(gem, gems, without)
      return "is in the Gemfile and not in the bundle: Bundler was told to leave its group out (BUNDLE_WITHOUT)." unless gems.key?(gem)
      return "is installed and not loaded: HTMSEEK_PLUGINS leaves it out (#{WITHOUT}#{short(gem)})." if without.include?(short(gem))

      "is installed and not loaded: HTMSEEK_PLUGINS names other plugins and neither #{gem} nor #{FOLDER}, which stands for all that comes with HTMseek."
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
    # @raise [PluginError] when it requires the library of a plugin that is not installed, or misspells a part of HTMseek
    # @raise [LoadError] for any other library that is not there
    def enter(entry)
      require entry.to_s
    rescue LoadError => e
      need = e.path.to_s[%r{\Ahtmseek/(\w+)\z}, 1] or raise
      gem, part = entry.basename(".rb").to_s, meant(need)
      raise PluginError, part ? misspelt(gem, need, part) : lacking(gem, need)
    end
  end
end
