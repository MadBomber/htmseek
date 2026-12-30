# Installation

This part is for the person who sets HTMseek up. It assumes that you are at home on a command line.

## What you need

| | |
|---|---|
| Ruby | 4.1 |
| PostgreSQL | with the extensions `vector` (pgvector) and `pg_trgm` |
| [LM Studio](https://lmstudio.ai) | serving on port 1234, with the models below |
| Memory | enough for a 35-billion-parameter model beside everything else |
| [Poppler](https://poppler.freedesktop.org) | only to read PDF files of [folders](../managing/folders.md): `brew install poppler`, or `poppler-utils` |
| Google Chrome | only to run the tests: some of them use the search page in a browser |

The models, as set in `config/models.yml`:

- `text-embedding-nomic-embed-text-v1.5`
- `qwen4-35b-a3b-mlx`

`openai/gpt-oss-20b` is set for HTM's own robots.

Everything is computed on this computer. Over the network only PubMed is asked, for feeds and MeSH headings.

## Setting up

```bash
bundle install
bin/rails db:prepare                           # accounts and jobs (SQLite)
bin/rails htmseek:database                       # the memory and its collections (PostgreSQL), empty
bin/rails htmseek:account EMAIL=you@example.org  # asks for a password
bin/dev                                        # the web server and the jobs
```

Open <http://localhost:3000>. There is no collection yet. Sign in, make one, and [add a source](../managing/sources.md) to it.

`bundle install` also fetches the plugins that come with HTMseek, such as the one for websites; each is a gem of its own. [Plugins](../managing/plugins.md#installing-a-plugin) says how to add others and how to leave one out. After a later `git pull`, run `bundle install` again.

??? note "Beside a checkout of HTM"
    HTM comes from GitHub. To use the sibling directory `../htm` instead, set `BUNDLE_GEMFILE=Gemfile.local`. In the htm_project, `asgard dev` does that.

## Coming from version 0.4

Version 0.4 was PubMed Atlas (`pubmed_atlas`). Its feeds and articles were in SQLite. [Moving from pubmed_atlas](moving.md) is the full procedure, with backup, checks and the way back. Follow it; what differs, in short:

- The database `pubmed_atlas_<env>` is now `htmseek_<env>`. Copy it to the new name before you run anything, or `htmseek:database` makes an empty one.
- The crew's answers moved: `mv storage/atlas storage/htmseek`.
- The `ATLAS_*` variables are ignored. They are now `HTMSEEK_*`.

Then:

```bash
bin/rails db:prepare         # accounts and jobs
bin/rails htmseek:database   # brings the memory's tables up to date and adds those of the collections
bin/rails htmseek:adopt      # feeds and articles become the collection "Down syndrome research"
```

## The first hours

Ten articles are enough to see something, but the counts and the graph say more with fifty or more. Then import [MeSH](mesh.md): the headings make narrowing and search clearly better.
