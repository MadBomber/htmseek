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
bin/rails db:prepare                           # feeds, accounts and jobs (SQLite)
bin/rails htmseek:database                       # the memory (PostgreSQL), empty
bin/rails htmseek:account EMAIL=you@example.org  # asks for a password
bin/dev                                        # the web server and the jobs
```

Open <http://localhost:3000>. HTMseek is empty and says so. Sign in and [add a feed](../managing/feeds.md).

??? note "Beside a checkout of HTM"
    HTM comes from GitHub. To use the sibling directory `../htm` instead, set `BUNDLE_GEMFILE=Gemfile.local`. In the htm_project, `asgard dev` does that.

## Starting with articles you have

If another HTM database already holds PubMed articles, such as the `htm_pubmed` of HTM's demo 14, begin with a copy of it. The original isn't changed, but nothing may be connected to it while it is copied.

```bash
createdb -T htm_pubmed htmseek_development   # instead of createdb by htmseek:database
bin/rails htmseek:database                    # brings the copy's tables up to date
bin/rails htmseek:adopt NAME="Down syndrome" URL="https://pubmed.ncbi.nlm.nih.gov/rss/search/…"
```

`htmseek:adopt` puts the articles that are there under that feed, so they aren't read a second time.

## The first hours

Ten articles are enough to see something, but topics become sensible only with fifty or more. Then import [MeSH](mesh.md): the headings make topics and search clearly better.
