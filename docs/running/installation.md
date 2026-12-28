# Installation

This part is for the person who sets HTMseek up. It assumes that you are at home on a command line.

## What you need

| | |
|---|---|
| Ruby | 4.1 |
| PostgreSQL | with the extensions `vector` (pgvector) and `pg_trgm` |
| [LM Studio](https://lmstudio.ai) | serving on port 1234, with the models below |
| Memory | enough for a 35-billion-parameter model beside everything else |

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

??? note "Beside a checkout of HTM"
    HTM comes from GitHub. To use the sibling directory `../htm` instead, set `BUNDLE_GEMFILE=Gemfile.local`. In the htm_project, `asgard dev` does that.

## Coming from version 0.4

Before there were collections, feeds and articles were in SQLite. Stop the application, back up the memory and `storage/`, then:

```bash
bin/rails htmseek:database   # brings the memory's tables up to date and adds those of the collections
bin/rails htmseek:adopt      # feeds and articles become the collection "Down syndrome research"
```

`htmseek:adopt` only reads the SQLite file and can be run again: what is there already is left alone. It says how many it took over, and names the articles that share a memory or have none any more. If somebody made a collection of that name by hand before, nothing is taken over, and it says what to do.

## The first hours

Ten articles are enough to see something, but topics become sensible only with fifty or more. Then import [MeSH](mesh.md): the headings make topics and search clearly better.
