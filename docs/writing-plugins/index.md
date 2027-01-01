# Writing a plugin

A plugin is how HTMseek learns something new: a place to read documents from, a field to read them as, a way to look. The core knows none of these by itself. PubMed, websites, folders, Obsidian vaults, the authors and the biomedical domain are plugins, and each is a gem with a repository of its own.

This guide is for somebody who wants to write one. Start with [your first plugin gem](first-source.md): it goes from an empty folder to a gem that HTMseek loads, and every command in it was run as printed. The other pages are the reference.

| To | Read |
|---|---|
| build one, step by step | [Your first plugin gem](first-source.md) |
| know a hook in full | [Sources](sources.md), [Enrichers](enrichers.md), [Facets, views and settings](facets-views-settings.md), [Domains and themes](domains-themes.md) |
| give it pages of its own: controllers, routes, scripts, CSS | [A plugin with pages](pages.md) |
| know what you may use of the core | [What a plugin may call](api.md) |
| know what your code must keep to | [Rules](rules.md), [Text is data](text-is-data.md) |
| test it | [Testing](testing.md) |
| give it a repository, CI and a release | [The gem](gem.md) |
| know what is not there | [Not possible yet](limits.md) |
| check that it is done | [Checklist](checklist.md) |

## What a plugin may do

A plugin brings any of these, and the core does the rest: it stores, compares, schedules, hands texts to the models, counts and draws.

| Hook | You give | It is for | Reference |
|---|---|---|---|
| Source | `plugin.source(Class)` | finding and fetching documents | [Sources](sources.md) |
| Enricher | `plugin.enricher(Class)` | asking somebody for more about stored documents | [Enrichers](enrichers.md) |
| Domain | `plugin.domain(Domain)` | how a collection's documents are read | [Domains and themes](domains-themes.md#domains) |
| Theme | `plugin.theme(Theme)` | how the application looks | [Domains and themes](domains-themes.md#themes) |
| Facets | `plugin.facets(*Facet)` | properties that documents are counted by | [Facets, views and settings](facets-views-settings.md#facets) |
| Views | `plugin.views(*View)` | a part of a page that you draw | [Facets, views and settings](facets-views-settings.md#views) |
| Settings | `plugin.settings(file)` | values somebody can change without code | [Facets, views and settings](facets-views-settings.md#settings) |

A registration may also say:

| Call | What it does |
|---|---|
| `plugin.vocabularies(*Vocabulary)` | lists of terms that your sources bring |
| `plugin.assets(folder)` | serves a folder from the root of the site |
| `plugin.extension(name, title:)` | an added ability that others can ask for by name |
| `plugin.engine(EngineClass)` | your Rails engine, for controllers and routes, see [a plugin with pages](pages.md) |
| `plugin.tables(prefix:, migrations:)` | your own tables in HTM's database. No plugin uses it yet |
| `plugin.needs(*names)` | the plugins that yours does not work without, see [below](#a-plugin-that-needs-another) |

Every call is optional and may be repeated.

## What is promised

[What a plugin may call](api.md) is the whole list of what the core offers a plugin: the classes of the hooks, `Htmseek.register`, a few classes for settings, requests, controllers and searches, and one script. **Nothing else is promised.** Everything else in `lib/htmseek`, `app/` and `public/js` may change at any time, without a word, and a plugin that uses it breaks.

A test holds every plugin to the list, your own tests included. HTMseek has a version, and it is an application and no gem, so a gemspec cannot depend on it. What holds a plugin to its HTMseek is the rule at the start: a plugin gem has HTMseek's first two numbers, see [the version](#the-version). Within those, a plugin says in its README which state of HTMseek it is built against, and its CI tests it against HTMseek's `develop`, see [the gem](gem.md#ci).

## What a plugin is

A plugin is a gem named `htmseek-<name>` with an entry file, `lib/htmseek-<name>.rb`, which calls `Htmseek.register` once.

```
htmseek-pages/
  htmseek-pages.gemspec            name htmseek-<name>, the gems it requires, the plugins it needs
  lib/htmseek-pages.rb             the entry file: requires the rest, registers
  lib/htmseek/pages.rb             the plugin's module and its constants
  lib/htmseek/pages/version.rb     Htmseek::Pages::VERSION
  lib/htmseek/pages/source.rb      one file for each class
  config/settings.yml              settings, if it has any
  config/domains/pages.yml         HTM profiles, if it brings a domain
  config/routes.rb                 routes, if it has controllers
  app/controllers/htmseek/pages/   controllers, if it has any
  public/plugins/pages/            scripts and style sheets, if it draws anything
  test/                            its own tests, which go with it
  docs/manual.md                   what it adds, for the people who use HTMseek
  README.md, CHANGELOG.md, LICENSE
```

Only the gemspec and the entry file are required.

- **The name** is `htmseek-<name>`, the name that the plugin registers under. HTMseek finds its plugins among the gems of its bundle by that beginning.
- **HTMseek is no dependency**, since it is no gem.
- **There is no `Rakefile`.** The tests of a plugin are run by HTMseek's tasks, in a checkout of HTMseek that is given the folder of the gem, see [testing](testing.md).
- **The files of the gem** are all that the plugin is made of, not only Ruby, see [the gem](gem.md#what-the-package-holds).

## Registering

```ruby
Htmseek.register "htmseek-pages", title: "Pages", role: "The pages that a site's sitemap names" do |plugin|
  plugin.source Htmseek::Pages::Source
end
```

The first argument is the plugin's full name. Without `htmseek-` it is the short name, `pages`, which is used in addresses and in view ids. The Plugins page has a card for each source, domain, theme and extension, under its own title and with the name of the gem; `title` names the card of a plugin that brings none of these. `role` says in a line what the plugin is for. No page shows it today.

A source or enricher class that lacks a method raises `Htmseek::PluginError` at once. After all plugins are loaded the whole set is checked, and HTMseek does not start when:

- a plugin name, source kind, enricher name, domain, theme, view id or settings section is registered twice;
- two plugins give one facet key two types;
- two table prefixes overlap, or one begins with `htmseek`;
- something registered is not well formed, such as a facet with no label;
- a plugin needs one that is not installed.

The message names the plugins.

One thing only gives a warning, in the log at the start and on the Plugins page: two plugins that describe a vocabulary of one name differently, for example with another title. Each collection then shows it as its domain does, or else its first source.

The plugins are loaded in the order of their names: that is the order of their facets and views. They are loaded once, at start. Restart the web server and the jobs after you change one.

## The version

The version of a plugin is that of its gem, which the gemspec takes from `Htmseek::Pages::VERSION`. No page shows it. It does two things.

**Its first two numbers are HTMseek's.** HTMseek has a version, `Htmseek::VERSION` in `lib/htmseek/version.rb`, whose first two numbers are those of the htm gem it is built on: HTMseek 0.4 is built on htm 0.4. A plugin gem for HTMseek 0.4 is a 0.4 too. The third number is free on both sides: yours counts your own changes, and HTMseek 0.4.3 loads a plugin 0.4.0 or 0.4.11.

A plugin gem of another 0.x is not loaded, and not left out quietly either. HTMseek does not start, and says which way the plugin is off, as the repair differs. For an older plugin:

```
htmseek-pages is version 0.3.2, older than this HTMseek, 0.4.0: a plugin is made for one HTMseek and has its first two numbers, 0.4. Get the one for this HTMseek with `bundle update htmseek-pages`. Nothing was started.
```

For a newer one, which fetching again would only bring again:

```
htmseek-pages is version 0.5.0, newer than this HTMseek, 0.4.0: a plugin is made for one HTMseek and has its first two numbers, 0.4. Update HTMseek, or go back to the plugins that came with it: `git checkout Gemfile.lock && bundle install`. Nothing was started.
```

A plugin that `HTMSEEK_PLUGINS` leaves out is not judged, so HTMseek starts without it, unless another plugin needs it.

So when HTMseek goes from 0.4 to 0.5, every plugin needs a 0.5, also one that has nothing to change. That is the point: a 0.5 of your plugin says that somebody ran it with HTMseek 0.5. A dependency on another plugin gem is written the same way, `spec.add_dependency "htmseek-files", "~> 0.4.0"`.

Only a plugin that is a gem of the bundle is held to this. A folder in `plugins/`, or one that `HTMSEEK_PLUGINS` names by its path, has no version that HTMseek could read, and is loaded as it is.

**A new version number makes each source of the plugin ask once more for what it could not take.** The version is part of what a source remembers having asked with. So when a change lets the plugin read what it refused before, raise the number, or those documents wait until their turn comes. What it costs: one request for every refused document of every source of that kind, at its next reading, and the pauses between tries begin again at one hour.

A new revision with the same number does not do this. Nothing else follows from the number: documents that were read are not read again for it.

## A plugin that needs another

A plugin that does not work without another one says so in its registration, with the short name that the other registers under:

```ruby
Htmseek.register "htmseek-pubmed", title: "PubMed", role: "Saved PubMed searches as a source" do |plugin|
  plugin.needs  "biomedical"
  plugin.source Htmseek::Pubmed::Source
end
```

Declare it when your plugin is wrong or useless without the other: its enricher works in the other's domain only, as PubMed's does with biomedical, or it is built on the other's library, as Obsidian is on that of the files plugin. Several names may be given, `htmseek-biomedical` is read as `biomedical`, and the call may be repeated.

The need is checked once all plugins are registered, so the order in which they load does not matter. When a needed plugin is not installed, HTMseek does not start, and says which plugin needs which, and what to install:

```
htmseek-pubmed needs the plugin biomedical, which is not installed. Install htmseek-biomedical (docs/managing/plugins.md says how), or take htmseek-pubmed out.
```

It does not start rather than leave your plugin out, because your entry file has run by then: its classes, its engine and its routes are loaded, and a source that is shown as not installed while its code runs would be worse than a refusal.

To use the other's library, require it by its name. Bundler puts the `lib` folder of every gem where Ruby looks:

```ruby
require "htmseek/files"
```

A plugin that requires `htmseek/<name>` of a plugin that is not installed is refused with the same message. When `<name>` is spelled nearly like a part of the core, the message names that part too. A deeper path, `require "htmseek/files/reader"`, gives a plain `LoadError`.

The core's own `lib` comes first where Ruby looks. So a plugin may not have the name of a part of the core, such as `http`, `graph`, `reader`, `settings`, `query` or `memory` (any file of `lib/htmseek`): HTMseek does not start with it, and says so. Nor does it start with plugins that need each other in a circle.

In the gemspec the need is also a dependency: `spec.add_dependency "htmseek-files"`. Keep the declaration all the same: it is what the Plugins page shows as *Needs*, and what HTMseek builds its test sets from. The gemspec is what `bin/rails "htmseek:test:plugin[folder]"` reads, which knows no registration.

Do not declare what your plugin can do without. An enricher that only runs in another plugin's domain or with another's extension says that with `needs_domain` and `needs_extension`, see [enrichers](enrichers.md): where the other is not installed it never runs.

## How somebody gets your plugin

Today a plugin is installed by a line in HTMseek's own `Gemfile`, in its group `plugins`, and `bundle install`:

```ruby
group :plugins do
  gem "htmseek-pages", github: "you/htmseek-pages", branch: "main"
end
```

A folder on the same computer is `gem "htmseek-pages", path: "../htmseek-pages"`, and a released gem is `gem "htmseek-pages", "~> 0.4.0"`. After `bundle install` and a restart, **Plugins** lists it. The six plugins that come with HTMseek are lines of this last kind.

Which of the installed plugins are loaded is said by `HTMSEEK_PLUGINS`. Without it all of them are. `HTMSEEK_PLUGINS=plugins:-pages` leaves yours out; the word `plugins` stands for all that comes with the bundle. [Plugins](../managing/plugins.md#what-htmseek_plugins-says) in the manual has the whole table.

Bundler puts the library of every gem where Ruby looks, and requires none of the plugins: Rails does not ask for the group `plugins`. HTMseek requires the entry files of those that `HTMSEEK_PLUGINS` lets in, and takes the libraries of the others away again. So a plugin that is left out is as absent as one that is not installed.

**The folder `plugins/` of HTMseek** is empty, and git ignores what is put into it. HTMseek still loads a folder with a `lib/htmseek-<name>.rb` that lies there, or anywhere that `HTMSEEK_PLUGINS` names. That is a way to try something, without a gemspec. It is not how a plugin is given to others: such a folder can use only the gems that HTMseek has, it has no version, and its tests have no place.

**A plugin that is installed is on.** There is no switch for it in the settings, and none is planned. Installing a plugin of your own changes two tracked files of HTMseek, `Gemfile` and `Gemfile.lock`, and so does every `git pull` that touches them. HTMseek does not look for plugin gems outside its `Gemfile`, and will not ([issue 118](https://github.com/MadBomber/htmseek/issues/118)).

## When a plugin is removed

Its documents stay and can be searched. Its sources are shown as not installed and are not read. A collection with its domain is read as *General*.

A plugin that another one needs cannot be removed alone: take out the one that needs it too, or HTMseek does not start.
