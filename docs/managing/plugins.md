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

Each is a gem with a repository of its own:

- websites: [`htmseek-web`](https://github.com/MadBomber/htmseek-web)
- the biomedical domain: [`htmseek-biomedical`](https://github.com/MadBomber/htmseek-biomedical)
- PubMed: [`htmseek-pubmed`](https://github.com/MadBomber/htmseek-pubmed), which needs the biomedical domain
- folders: [`htmseek-files`](https://github.com/MadBomber/htmseek-files)
- Obsidian vaults: [`htmseek-obsidian`](https://github.com/MadBomber/htmseek-obsidian), which needs the folders
- authors and where they work: [`htmseek-authors`](https://github.com/MadBomber/htmseek-authors)

The folder `plugins/` of HTMseek is empty: it is for plugins of your own.

**A plugin of your own, or of somebody else.** It is a folder with `lib/htmseek-<name>.rb` in it; a checkout of a plugin's repository is one. Put it in `plugins/`, or keep it anywhere and name it in `HTMSEEK_PLUGINS` beside the word `plugins`:

```sh
git clone https://github.com/somebody/htmseek-shed /home/me/my-plugins/htmseek-shed
HTMSEEK_PLUGINS=plugins:/home/me/my-plugins bin/dev
```

Nothing that Git tracks is changed by that, so `git pull` never meets it. Bundler does not see such a plugin: it can only use the gems that HTMseek has already. HTMseek's `Gemfile` and `Gemfile.lock` are the only ones; there is no second file for gems of your own.

## What `HTMSEEK_PLUGINS` says

Without it, everything that comes with HTMseek is loaded. With it, exactly what it names is, joined with `:`:

| Word | Stands for |
|---|---|
| `plugins` | all that comes with HTMseek: the folder `plugins/` and every plugin that is a gem of the bundle. It is the whole value when you set none |
| `htmseek-web` | that gem of the bundle, by its name |
| a folder | one that holds plugins, or that is one. It has to be there |
| `-web` | without that plugin |

```sh
HTMSEEK_PLUGINS=plugins:/home/me/my-plugins bin/dev  # all that comes with HTMseek, and your own
HTMSEEK_PLUGINS=plugins:-web bin/dev                 # all that comes with HTMseek but the websites
HTMSEEK_PLUGINS=plugins:../htmseek-web bin/dev       # the websites from a checkout of your own, not from the bundle
HTMSEEK_PLUGINS=htmseek-files:htmseek-web bin/dev    # folders and websites, and nothing else
HTMSEEK_PLUGINS= bin/dev                             # none
```

- A value from before the plugins were gems, such as `plugins:/home/me/my-plugins`, means what it meant: `plugins` was all that came with HTMseek then, and it is now.
- A folder with a plugin wins over the gem of the same name in the bundle, so a checkout takes the place of what is installed.
- **HTMseek does not start** with a word that is neither a folder that is there nor a gem of the bundle (`htmseek-webb`), nor when `-name` names a plugin that is not there. The sentence names the word and what there is.
- **A plugin that is in the bundle and not loaded is named** in the log at start and at the top of the *Plugins* page and of every *Sources* page, with the reason: the value leaves it out, the value names others and not `plugins`, or Bundler was told to leave the group out (`BUNDLE_WITHOUT=plugins`). Its sources are not read until it is loaded again.

A gem that is left out cannot be used by the others either. A plugin that [another one needs](../writing-plugins/index.md#a-plugin-that-needs-another) cannot be left out alone.

## In a Docker image

The image is built with `bundle install` from the `Gemfile` and `Gemfile.lock`, so it holds the plugins that come with HTMseek. A plugin of your own is a folder there as well: copy it in an image of yours that begins `FROM` this one, or mount it, and name it.

```dockerfile
FROM htmseek
COPY my-plugins /rails/my-plugins
ENV HTMSEEK_PLUGINS=plugins:/rails/my-plugins
```

This was not tried: the image itself does not build yet, see [Backup and production](../running/operations.md).

## After an update

```sh
git pull
bundle install
```

Since the plugins are gems, `bundle install` is what brings a plugin's new version, and it is needed after every `git pull` that changed `Gemfile.lock`. HTMseek does not start with a bundle that is older than `Gemfile.lock`: Bundler says which gem is missing. An installation from before the plugins were gems needs this one step and no other: its sources, documents and settings stay as they are, and so does its `HTMSEEK_PLUGINS` if it has one with the word `plugins` in it. One that names single folders of `plugins/` and not `plugins` (`plugins/files:plugins/web`) names each plugin that has become a gem by its gem from now on (`htmseek-files:htmseek-web`; `plugins/biomedical` and `plugins/pubmed` are `htmseek-biomedical` and `htmseek-pubmed`, `plugins/obsidian` is `htmseek-obsidian`); HTMseek does not start until it does, and says so.

Each source of a plugin that has become a gem then asks once more for what it could not take before: one request for each such page of a website, one look at each such file of a folder or a vault. It does so whenever the version number of its plugin is another, not with every new revision of it.

If a source or a collection needs a plugin that is not installed, the page names it at the top.
