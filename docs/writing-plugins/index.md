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

Only the entry file is required. HTMseek looks for `lib/htmseek-*.rb` in each place that `HTMSEEK_PLUGINS` names: a folder that holds plugins, the folder of one plugin, or the name of a gem of the bundle that is one (`htmseek-web`). Without it, the places are `plugins` and every gem of the bundle whose name begins with `htmseek-`. They are joined with `:`, and relative folders start at the application's folder. A folder may be a symbolic link, or lie behind one, and so may a single plugin in it:

```sh
HTMSEEK_PLUGINS=plugins:htmseek-web:/home/me/my-plugins bin/dev
```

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
  Rakefile                         rake test, in a checkout of HTMseek
  README.md, CHANGELOG.md, LICENSE
```

- **The name** is `htmseek-<name>`, the name that the plugin registers under. HTMseek finds its plugins among the gems by that beginning.
- **HTMseek is no dependency.** It is an application and no gem. Say in the README which state of it the gem is built against.
- **The files of the gem include `test/`** when the application's tests of your plugin use something of it, as those of websites use `test/web_case.rb`. `Htmseek::Plugins.home("pages")` is the folder of the plugin as it is loaded.
- **A new version** makes each of its sources ask once more for what it could not take: the version of the gem is part of what a source remembers having asked with.
- **To be installed**, the gem is named in a `Gemfile.plugins`, see [Plugins](../managing/plugins.md#installing-a-plugin). One that comes with HTMseek is a line in the group `plugins` of HTMseek's `Gemfile`, and has its tests with the application installed in `test/plugins/installed/<name>` there.

[Testing](testing.md#a-plugin-that-is-a-gem) says how its tests run.

## When a plugin is removed

Its documents stay and can be searched. Its sources are shown as not installed and are not read. A collection with its domain is read as *General*.

A plugin that another one needs cannot be removed alone: take out the one that needs it too, or HTMseek does not start.
