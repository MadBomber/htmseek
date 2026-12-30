# Plugins

**Plugins** in the bar on the left shows what is installed. You need an [account](accounts.md). A plugin brings one of four kinds of thing:

| Heading | What it is | Where it is used |
|---|---|---|
| Sources | how to obtain documents | attached to a collection, any number of times |
| Domains | how to read documents | each collection picks one |
| Themes | how the application looks | each person picks one |
| Extensions | an added ability | in every collection |

Each card says what the thing brings, such as facets, enrichers with what each needs, or kinds of names, and where it is used. An administrator gets links to its [settings](../running/settings.md).

To make one of your own, see [Writing a plugin](../writing-plugins/index.md).

Nothing is changed on this page. Which plugins are installed is decided where HTMseek is set up, as follows.

## Installing a plugin

A plugin is a gem, such as [`htmseek-web`](https://github.com/MadBomber/htmseek-web) for websites, or a folder in `plugins/`. Changing which are installed needs a restart of the web server and of the jobs.

**The plugins that come with HTMseek.** HTMseek's `Gemfile` names them, in its group `plugins`, and Bundler fetches them:

```sh
bundle install
```

Each is a gem with a repository of its own. Websites are `htmseek-web`. PubMed, the biomedical domain, authors, folders and Obsidian vaults are still folders in `plugins/` and are becoming gems one by one.

**A plugin of somebody else, as a gem.** Write a file `Gemfile.plugins` beside the `Gemfile`, with a line for each, and run `bundle install`:

```ruby
gem "htmseek-shed", github: "somebody/htmseek-shed"
gem "htmseek-barn", path: "/home/me/htmseek-barn"
```

Git does not track that file, so `git pull` never touches it. While it is there, Bundler writes what it resolved to `Gemfile.plugins.lock`, which begins as a copy of `Gemfile.lock`, and leaves `Gemfile.lock` as it came. After a `git pull` that changed `Gemfile.lock`, delete `Gemfile.plugins.lock` and run `bundle install` again, so that it begins anew from what came.

**A plugin as a folder.** Put it in `plugins/`, or name its folder in `HTMSEEK_PLUGINS`. Bundler does not see it, so it can only use gems that HTMseek has already.

## Leaving one out

Without `HTMSEEK_PLUGINS`, every plugin in `plugins/` and every gem of the bundle whose name begins with `htmseek-` is loaded. Set it to name those you want and no others, joined with `:`. Each is the name of a gem, a folder that holds plugins, or the folder of one:

```sh
HTMSEEK_PLUGINS=plugins:htmseek-web bin/dev          # the folder plugins/ and the websites
HTMSEEK_PLUGINS=plugins:../htmseek-web bin/dev       # the websites from a checkout of your own, not from the bundle
HTMSEEK_PLUGINS= bin/dev                             # none
```

A gem that is left out cannot be used by the others either. A plugin that [another one needs](../writing-plugins/index.md#a-plugin-that-needs-another) cannot be left out alone.

## After an update

```sh
git pull
bundle install
```

Since the plugins are gems, `bundle install` is what brings a plugin's new version, and it is needed after every `git pull` that changed `Gemfile.lock`. An installation from before websites were a gem needs this one step and no other: its sources, documents and settings stay as they are. Each website source then asks once more for the pages that it could not take before, as it does after every new version of its plugin.

If a source or a collection needs a plugin that is not installed, the page names it at the top.
