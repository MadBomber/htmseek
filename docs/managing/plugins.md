# Plugins

HTMseek itself knows nothing of PubMed, of folders or of medicine. A plugin brings each of these. This manual describes the core: what is there whatever is installed. What a plugin adds is described in the manual of that plugin, and the list below leads to each.

## The six plugins

`bundle install` fetches all six, and all six are loaded unless you say otherwise.

A plugin's version follows HTMseek's: its first two numbers are those of the HTMseek it is for, so a plugin 0.4 belongs to HTMseek 0.4. See [Versions](../running/operations.md#versions). HTMseek does not start with a plugin of another 0.x; [When a plugin does not fit](../running/operations.md#when-a-plugin-does-not-fit) has the sentence and what to do.

| Plugin | What it adds | Its manual |
|---|---|---|
| `htmseek-files` | the source kind **Folder**: the Markdown, text and PDF files of a folder | [files](https://github.com/MadBomber/htmseek-files/blob/main/docs/manual.md) |
| `htmseek-obsidian` | the source kind **Obsidian vault**: notes with their links, tags and properties. It needs `htmseek-files` | [obsidian](https://github.com/MadBomber/htmseek-obsidian/blob/main/docs/manual.md) |
| `htmseek-web` | the source kind **Website**: the pages of a site, by its sitemap or its links | [web](https://github.com/MadBomber/htmseek-web/blob/main/docs/manual.md) |
| `htmseek-pubmed` | the source kind **PubMed**: saved PubMed searches. It needs `htmseek-biomedical` | [pubmed](https://github.com/MadBomber/htmseek-pubmed/blob/main/docs/manual.md) |
| `htmseek-biomedical` | the domain **Biomedical**: diseases, chemicals, genes and other names of medical texts, and MeSH | [biomedical](https://github.com/MadBomber/htmseek-biomedical/blob/main/docs/manual.md) |
| `htmseek-authors` | the extension **Authors**: the People panel of a search, and who wrote a document | [authors](https://github.com/MadBomber/htmseek-authors/blob/main/docs/manual.md) |

The core brings the domain **General**, the themes **Light** and **Dark**, the facet **Source**, and the source kind **Memories of HTM**: [what the htm command wrote](sources.md#memories-of-the-htm-command).

## The Plugins page

**Plugins** in the rail shows what is installed. You need an [account](accounts.md). Nothing is changed on this page.

![The Plugins page: a card for each source kind, with what it brings and where it is used](../images/plugins.webp)

A plugin brings one of four kinds of thing:

| Heading | What it is | Where it is used |
|---|---|---|
| Sources | how to obtain documents | attached to a collection, any number of times |
| Domains | how to read documents | each collection picks one |
| Themes | how the application looks | each person picks one |
| Extensions | an added ability | in every collection |

Each card names the gem it comes from, what it brings (facets, a vocabulary, enrichers, kinds of name) and where it is used. An administrator also gets a link to its section of the [Settings](../running/settings.md).

## Installing a plugin

A plugin is a gem. Three things decide whether it runs.

**1. A line in the `Gemfile`.** The six plugins have theirs already, in the group `plugins`. Another plugin gets a line of the same form there:

```ruby
gem "htmseek-web", "~> 0.4.0"
```

The first two numbers are HTMseek's. A plugin that is not on rubygems.org is named by its repository, see [how somebody gets your plugin](../writing-plugins/index.md#how-somebody-gets-your-plugin).

**2. `bundle install`.** It fetches the gems that the `Gemfile` names.

```bash
bundle install
```

**3. `HTMSEEK_PLUGINS`.** This variable says which of the installed plugins are loaded.

Stop and start HTMseek after any of the three: the web server and the jobs read the plugins when they start.

There is no switch for a plugin on the Settings page, and none is planned: a plugin that is installed is on. Most do nothing until they are used, a source when it is attached to a collection and a domain when a collection picks it.

## What `HTMSEEK_PLUGINS` says

Without this variable, every plugin of the bundle is loaded. With it, exactly what it names is loaded, the names joined with `:`.

| Word | Stands for |
|---|---|
| `plugins` | every plugin gem of the bundle, and every folder in `plugins/`. It is the whole value when you set none |
| `htmseek-web` | that gem alone, by its name |
| `-web` | without that plugin |
| a folder | a plugin that is a folder, or a folder that holds some. It has to be there |

To run without the websites, for example:

```bash
HTMSEEK_PLUGINS=plugins:-web bin/dev
```

## When a plugin is left out

HTMseek tells you, and loses nothing.

- A plugin that is in the bundle and not loaded is named at the top of the Plugins page and of every Sources page, with the reason.
- Its sources stay attached and keep their documents. They are not read until the plugin is loaded again.
- A collection whose domain is missing is read as General until the plugin is back, and the Collections page says so.
- A plugin that another one needs cannot be left out alone: `-files` with the Obsidian plugin loaded stops the start, and the message says why.
- A word that names nothing, such as `htmseek-webb`, stops the start. The message names the word.

![The Plugins page with the website plugin left out: a line at the top names it and the reason](../images/plugins-left-out.webp)

## A plugin of your own

The folder `plugins/` of HTMseek is empty. It is for plugins that are folders, not gems: your own, or a checkout of one. [Writing a plugin](../writing-plugins/index.md) says how to make one.

### In a Docker image

Docker is [not offered yet](../running/operations.md#not-offered-now). This much was tried: the image holds the plugins that the `Gemfile` names, and a plugin of your own is a folder there too. Put it in a folder `my-plugins`, such as `my-plugins/htmseek-garden`, and beside that a `Dockerfile` for an image that begins with HTMseek's:

```dockerfile
FROM htmseek
COPY my-plugins /rails/my-plugins
ENV HTMSEEK_PLUGINS=plugins:/rails/my-plugins
```

```bash
docker build -t my-htmseek .
```

Start `my-htmseek` in place of `htmseek`. Without an image of your own, mount the folder: add `-v "$PWD/my-plugins:/rails/my-plugins:ro" -e HTMSEEK_PLUGINS=plugins:/rails/my-plugins` to the `docker run` of HTMseek.

Such a plugin can use only the gems that HTMseek has.
