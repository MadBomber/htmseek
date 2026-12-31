# Writing a plugin

A plugin is how HTMseek learns something new: a place to read documents from, a field to read them as, a way to look. The core knows none of these by itself. PubMed, the authors and the biomedical domain are plugins.

Start with [your first source](first-source.md). It builds a small plugin from an empty folder to a passing test. The other pages are the reference; [what a plugin may call](api.md) is the whole list of what the core offers.

## What a plugin is

A plugin is a folder with an entry file, `lib/htmseek-<name>.rb`, which calls `Htmseek.register` once. With a gemspec beside it, the folder is a gem; [below](#a-plugin-as-a-gem) says what that adds.

```
plugins/pages/
  lib/htmseek-pages.rb             the entry file: requires the rest, registers
  lib/htmseek/pages.rb             the plugin's module and its constants
  lib/htmseek/pages/source.rb      one file for each class
  config/settings.yml              settings, if it has any
  config/domains/pages.yml         HTM profiles, if it brings a domain
  config/routes.rb                 routes, if it has controllers
  app/controllers/htmseek/pages/   controllers, if it has any
  public/plugins/pages/            browser modules, if it draws anything
```

Only the entry file is required. HTMseek looks for `lib/htmseek-*.rb` in each place that `HTMSEEK_PLUGINS` names: a folder that holds plugins, the folder of one plugin, the name of a gem of the bundle that is one (`htmseek-web`), or the word `plugins`, which stands for all that comes with HTMseek: the folder `plugins/` and every gem of the bundle whose name begins with `htmseek-`. Without it, the value is `plugins`. The words are joined with `:`, and relative folders start at the application's folder. A folder may be a symbolic link, or lie behind one, and so may a single plugin in it. `-pages` leaves the plugin `pages` out. [Plugins](../managing/plugins.md#what-htmseek_plugins-says) has the whole table, and what stops the start.

```sh
HTMSEEK_PLUGINS=plugins:/home/me/my-plugins bin/dev
```

Of two plugins with one name, the one in a folder is loaded and the gem of the bundle is not. The plugins are loaded in the order of their names, wherever they are installed: that is the order of their facets and views.

Bundler puts the library of every gem where Ruby looks, and requires none of the plugins: they are in the group `plugins` of the `Gemfile`, which Rails does not ask for. HTMseek requires the entry files of those that `HTMSEEK_PLUGINS` lets in, and takes the libraries of the others away again. So a plugin that is left out is as absent as a folder that is not there.

Plugins are loaded once, at start. Restart the web server and the jobs after you change one.

## The seven hooks

| Hook | You give | It is for | Reference |
|---|---|---|---|
| Source | `plugin.source(Class)` | finding and fetching documents | [Sources](sources.md) |
| Enricher | `plugin.enricher(Class)` | asking somebody for more about stored documents | [Enrichers](enrichers.md) |
| Domain | `plugin.domain(Domain)` | how a collection's documents are read | [Domains and themes](domains-themes.md#domains) |
| Theme | `plugin.theme(Theme)` | how the application looks | [Domains and themes](domains-themes.md#themes) |
| Facets | `plugin.facets(*Facet)` | properties that documents are counted by | [Facets, views and settings](facets-views-settings.md#facets) |
| Views | `plugin.views(*View)` | a part of the page that you draw | [Facets, views and settings](facets-views-settings.md#views) |
| Settings | `plugin.settings(file)` | values somebody can change without code | [Facets, views and settings](facets-views-settings.md#settings) |

A registration may also say:

| Call | What it does |
|---|---|
| `plugin.vocabularies(*Vocabulary)` | lists of terms that your sources bring |
| `plugin.assets(folder)` | serves a folder from the root of the site |
| `plugin.extension(name, title:)` | an added ability that others can ask for by name |
| `plugin.engine(EngineClass)` | your Rails engine, for controllers and routes |
| `plugin.tables(prefix:, migrations:)` | your own tables in HTM's database |
| `plugin.needs(*names)` | the plugins that yours does not work without, see [below](#a-plugin-that-needs-another) |

Every call is optional and may be repeated.

## Registering

```ruby
Htmseek.register "htmseek-pages", title: "Pages", role: "The pages that a site's sitemap names" do |plugin|
  plugin.source Htmseek::Pages::Source
end
```

The first argument is the plugin's full name. Without `htmseek-` it is the short name, `pages`, which is used in addresses and in view ids. `title` and `role` are what the Plugins page shows.

A source or enricher class that lacks a method raises `Htmseek::PluginError` at once. After all plugins are loaded the whole set is checked, and HTMseek does not start when:

- a plugin name, source kind, enricher name, domain, theme, view id or settings section is registered twice;
- two plugins give one facet key two types;
- two table prefixes overlap, or one begins with `htmseek`;
- something registered is not well formed, such as a facet with no label;
- a plugin needs one that is not installed.

The message names the plugins.

One thing only gives a warning, in the log at the start and on the Plugins page: two plugins that describe a vocabulary of one name differently, for example with another title. Each collection then shows it as its domain does, or else its first source.

## A plugin that needs another

A plugin that does not work without another one says so in its registration, with the short name that the other registers under:

```ruby
Htmseek.register "htmseek-pubmed", title: "PubMed", role: "Saved PubMed searches as a source" do |plugin|
  plugin.needs  "biomedical"
  plugin.source Htmseek::Pubmed::Source
end
```

Declare it when your plugin is wrong or useless without the other: it makes collections of the other's domain, as PubMed does with biomedical, or it is built on the other's library, as Obsidian is on that of the files plugin. Several names may be given, `htmseek-biomedical` is read as `biomedical`, and the call may be repeated.

The need is checked once all plugins are registered, so the order in which they load does not matter. When a needed plugin is not installed, HTMseek does not start, and says which plugin needs which, and what to install:

```
htmseek-pubmed needs the plugin biomedical, which is not installed. Install htmseek-biomedical (docs/managing/plugins.md says how), or take htmseek-pubmed out.
```

It does not start rather than leave your plugin out, because your entry file has run by then: its classes, its engine and its routes are loaded, and a source that is shown as not installed while its code runs would be worse than a refusal.

To use the other's library, require it by its name. The `lib` folder of every plugin is where Ruby looks for libraries, as that of a gem is:

```ruby
require "htmseek/files"
```

A plugin that requires the library of one that is not installed is refused with the same message. In a plugin that is a gem, the need is also a dependency in the gemspec: `htmseek-pubmed` on `htmseek-biomedical`, `htmseek-obsidian` on `htmseek-files`. Keep the declaration all the same: it is what the Plugins page shows as *Needs*, and what `bin/rails htmseek:test:sources` builds its sets from. The gemspec is what `bin/rails htmseek:test:plugin[folder]` reads, which knows no registration.

Do not declare what your plugin can do without. An enricher that only runs in another plugin's domain or with another's extension says that with `needs_domain` and `needs_extension`, see [enrichers](enrichers.md): where the other is not installed it just never runs.

## A plugin as a gem

The plugins that come with HTMseek are gems, each with a repository of its own; [`htmseek-web`](https://github.com/MadBomber/htmseek-web) is the one to copy from. The folder is the same as above, with these beside it:

```
htmseek-pages/
  htmseek-pages.gemspec            name htmseek-<name>, the gems it requires, the plugins it needs
  lib/htmseek/pages/version.rb     Htmseek::Pages::VERSION
  test/                            its own tests, which go with it
  README.md, CHANGELOG.md, LICENSE
```

- **The name** is `htmseek-<name>`, the name that the plugin registers under. HTMseek finds its plugins among the gems by that beginning.
- **HTMseek is no dependency.** It is an application and no gem. Say in the README which state of it the gem is built against.
- **A gem with pages** has them where a folder has them: the controllers of its engine in `app/`, its routes in `config/routes.rb`, and its scripts and style sheets in `public/plugins/<name>/`. HTMseek mounts the engine and serves the files from the folder of the gem, wherever Bundler put it; `plugin.assets` in the registration names that folder from the entry file (`Pathname(__dir__).join("../public")`). [`htmseek-authors`](https://github.com/MadBomber/htmseek-authors) is the one to copy. Its tests in a browser are tests of the application with it installed.
- **There is no `Rakefile`.** The tests of a gem are run by HTMseek's tasks, in a checkout of HTMseek that is given the folder of the gem, see [testing](testing.md#a-plugin-that-is-a-gem). The README of the gem names the commands.
- **The files of the gem include `test/`** when the application's tests of your plugin use something of it, as those of websites use `test/web_case.rb`. `Htmseek::Plugins.home("pages")` is the folder of the plugin as it is loaded.
- **A new version number** makes each of its sources ask once more for what it could not take: `Htmseek::Pages::VERSION` is part of what a source remembers having asked with. A new revision with the same number does not. So when a change lets the plugin read what it refused before, raise the number, or those pages wait until their turn comes. What it costs: one request for every refused page of every source of that kind, at its next reading, and the pauses between tries begin again at one hour.
- **To be installed** by somebody else, the gem is cloned into a folder that `HTMSEEK_PLUGINS` names, see [Plugins](../managing/plugins.md#installing-a-plugin). Then it can use only the gems that HTMseek has. One that comes with HTMseek is a line in the group `plugins` of HTMseek's `Gemfile`, and has its tests with the application installed in `test/plugins/installed/<name>` there.
- **What the gemspec lists as files** is all that the plugin is made of, not only Ruby: `app/`, `public/`, `config/` with `routes.rb`, and in `test/` the fixtures that are no `.rb` (a PDF, a picture, a vault of notes, JSON, `.mjs`), and in `lib/tasks` the `.rake` files that its engine brings. A glob of `lib/**/*.rb` and `test/**/*.rb` leaves them out, and `test/**/*` still leaves out every name that begins with a dot (a hidden file of a made-up folder, `.obsidian` of a made-up vault) unless it is given `File::FNM_DOTMATCH`. Bundler checks out the whole repository, so nothing is missed while the gem is fetched from there: build the gem (`gem build`), unpack it and run its tests from that folder before you release it. `htmseek-files.gemspec` is one to copy.
- **A plugin gem that needs another** names it in the gemspec (`add_dependency "htmseek-files"`) and declares it with `plugin.needs`. While the other is not released, the gem's own `Gemfile` needs a line for it, `gem "htmseek-files", github: "MadBomber/htmseek-files"`, since a gemspec cannot say where a gem is fetched from.
- **What the application says when a needed plugin is missing** is a test of the application, in `test/plugins/installed/<name>` there, and none of the gem: it starts a process without Bundler (`test/support/alone.rb`), which cannot find a gem by its name, and it names `Htmseek::Plugins`, which a plugin's own tests may not. There it names each plugin by the folder it is loaded from, `Htmseek::Plugins.home("files")`, and compares with `Htmseek::Plugins.lacking`, not with a sentence written out.
- **The own tests of a gem that needs another** run with the other as the application's bundle has it, in the revision that `Gemfile.lock` names: a test that needs no Rails loads no plugins, and Bundler is what puts the library where Ruby looks. To run them with a checkout of the other, put its `lib` folder first and start the tests directly, `RUBYLIB=$PWD/lib:$PWD/../htmseek-files/lib bin/rails test ../htmseek-obsidian/test`. The tasks `htmseek:test:plugin` and `htmseek:test:source` cannot do this: they load the application, and the library would be loaded from both places.

[Testing](testing.md#a-plugin-that-is-a-gem) says how its tests run.

### The revision that HTMseek names, and the gem's `main`

HTMseek's `Gemfile.lock` names one revision of each plugin gem. That is what an installation runs and what the application's gate tests: `bin/rails htmseek:test:gems` runs the own tests of every plugin gem of the bundle, and `asgard quality` has it as *Plugin Gems*. The gem's own CI tests the head of its `main` against the application's `develop`, on every push, once a week, and when it is started by hand. So each side notices when the other has left it behind, and neither is changed by the other's merge.

The rule: **`develop` of the application is never red**, so its lock always names a revision that passes with it. The revision moves with a pull request of the application that runs `bundle update htmseek-<name>` and changes nothing else in `Gemfile.lock`. The gem's `main` may be ahead of the lock for as long as nothing in the application needs what is new.

A change that needs both sides:

1. A branch in each. In the application's branch, test with the gem's branch from its folder: `bin/rails "htmseek:test:plugin[../htmseek-pages]"` and `bin/rails "htmseek:test:source[pages,../htmseek-pages]"`. In the gem's pull request, start its CI by hand with `htmseek_ref` set to the application's branch: that run is the proof, the one against `develop` may be red.
2. **The gem is merged first.** Its `main` is then red against `develop` when the change needs the new core; that is expected, and it is the only thing that is red.
3. The application's pull request carries its change and the new lock together (`bundle update htmseek-pages`). Its gate is green at once, since the lock names the merged revision.
4. After that merge, start the gem's CI on `main` once: it is green again.

When the old revision of the gem passes with the new core, the application may be merged first and the lock moved later; when the new gem passes with the old core, there is no red at all. Make changes so, where you can: add to the core before a gem uses it, and take away from it only after no locked revision does.

### Releasing a plugin gem

None of the gems that come with HTMseek is released yet: HTMseek takes each from its repository, at the revision that its `Gemfile.lock` names. A release is made in the gem's repository, in the owner's workspace, by the tasks of its `.loki`. Nobody releases without the owner's word.

1. **The order.** A gem that another needs is released first: `htmseek-biomedical` before `htmseek-pubmed`, `htmseek-files` before `htmseek-obsidian`. Once the needed gem is on rubygems.org, the `github:` line for it leaves the other's own `Gemfile`, and with it the `Gemfile`, which has nothing else.
2. **Before.** On `main`, with nothing uncommitted, at a state that passes with HTMseek's `develop` (the gem's CI). `CHANGELOG.md` names the version with its date and no longer "not released", `lib/htmseek/<name>/version.rb` has the number, and the README says which state of HTMseek the version is built against.
3. **`asgard quality`** runs every gate, in a checkout of HTMseek (`HTMSEEK_APP`): the plugin's own tests, after them the set of a source or, for a domain, HTMseek's tests of it as it is installed, RuboCop in HTMseek's style, the spelling, and the others. Reek, Flay and Flog are not held, as in HTMseek. The gems that the plugin runs with are HTMseek's, so they are audited there (`asgard bundler_audit_check` in HTMseek, on its `Gemfile.lock`) and not in the gem. No gate may fail. The set and the installed tests write to the test database of the checkout.
4. **`asgard build`** runs the same and builds `pkg/htmseek-<name>-<version>.gem`. One of the gates, `package_check`, refuses a package that would hold a file which git does not track: the gemspec takes its files from the disk, and what a Mac or an editor left in a packaged folder would go into the gem unseen. When the gemspec's list of files changed, look into the package (`gem unpack`) and run the plugin's own tests from the unpacked folder, `bin/rails "htmseek:test:plugin[folder]"`: an installation from rubygems.org has only what is in the package.
5. **`asgard release`** refuses every branch but `main`, runs 3 and 4, asks, refuses a tree with changes and a tag that is there already, and then: `git tag v<version>`, `git push`, `git push origin v<version>`, `gem push pkg/htmseek-<name>-<version>.gem`. The gemspec asks for a second factor (`rubygems_mfa_required`) and lets the gem be pushed to rubygems.org alone (`allowed_push_host`). The tag is pushed before the gem: when `gem push` fails, push the package by hand, as a second `asgard release` stops at the tag.
6. **In HTMseek afterwards**, as a change of its own with its gates: the gem's line in the group `plugins` of the `Gemfile` names a version and no repository, `gem "htmseek-pages", "~> 0.1"`, then `bundle install`. `Gemfile.lock` names the version from then on, and what is said above of the locked revision holds for it: a change of the gem reaches HTMseek by a release and `bundle update htmseek-pages`.

`asgard install` puts the built package among the gems of the machine. HTMseek does not take it from there, since its bundle says where each gem comes from. A process that is started without Bundler finds it by its name, though, so uninstall it when you have looked: `gem uninstall htmseek-pages`.

## When a plugin is removed

Its documents stay and can be searched. Its sources are shown as not installed and are not read. A collection with its domain is read as *General*.

A plugin that another one needs cannot be removed alone: take out the one that needs it too, or HTMseek does not start.
