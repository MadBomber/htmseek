# Installing on a Mac

HTMseek runs on your own computer. You install it from its source, in a terminal. This page assumes that you can use one, and that [Homebrew](https://brew.sh) is installed.

Only this way of running it is offered now. The Docker image does not build ([issue #114](https://github.com/MadBomber/htmseek/issues/114)), and there is no hosted HTMseek.

## What must be there

| What | Why | How to check |
|---|---|---|
| Ruby 4.1 | HTMseek is written in it | `ruby -v` |
| PostgreSQL with the extensions `vector` and `pg_trgm` | holds the documents and all that was read in them | see below |
| [LM Studio](https://lmstudio.ai), with three models | the models that read your documents run in it, on your computer | `lms ps` |
| [Poppler](https://poppler.freedesktop.org) | only for PDF files in a folder or a vault: it brings the program `pdftotext` | `pdftotext -v` |

### PostgreSQL

With Homebrew, PostgreSQL and the extension `vector` are two packages; `pg_trgm` comes with PostgreSQL.

```bash
brew install postgresql@18 pgvector
brew services start postgresql@18
```

To check that both extensions can be had:

```bash
psql -d postgres -c "select name from pg_available_extensions where name in ('vector', 'pg_trgm')"
```

It must list both names. HTMseek turns them on in its own database by itself.

### The models

Install LM Studio, and download these three models in it:

| Model | What it does | Size when loaded |
|---|---|---|
| `text-embedding-nomic-embed-text-v1.5` | turns a text into numbers, for the search by meaning | under 100 MB |
| `qwen4-35b-a3b-mlx` | reads the documents: tags, statements, names. It also answers in Ask | about 32 GB |
| `openai/gpt-oss-20b` | named in `config/models.yml` for the robots of HTM itself. It was never loaded while this manual was written | about 12 GB |

The large model decides what computer you need: it has to fit into memory beside everything else. [Settings](settings.md#the-models) says how to name other models.

Start LM Studio's server, and check it:

```bash
lms server start
lms server status
```

The answer must be `The server is running on port 1234.`

### Poppler

```bash
brew install poppler
```

Without it HTMseek runs, and PDF files are not read. The manual of [htmseek-files](https://github.com/MadBomber/htmseek-files/blob/main/docs/manual.md) says more.

## Install HTMseek

```bash
git clone https://github.com/MadBomber/htmseek.git
cd htmseek
bundle install
```

`bundle install` fetches what HTMseek needs, the six [plugins](../managing/plugins.md) among it. It takes some minutes the first time.

Then make the databases, and an account for yourself:

```bash
bin/rails db:prepare
bin/rails htmseek:database
bin/rails htmseek:account EMAIL=you@example.org
```

| Command | What it does |
|---|---|
| `bin/rails db:prepare` | makes two small files in `storage/` for the accounts and the jobs |
| `bin/rails htmseek:database` | makes the PostgreSQL database `htmseek_development`, empty, and its tables. It ends with `htmseek_development is ready.` |
| `bin/rails htmseek:account EMAIL=…` | asks for a password of ten characters or more, and ends with `you@example.org can sign in, as an administrator.` |

!!! note "Errors from the first command"
    On a new installation `bin/rails db:prepare` prints many lines that say `database "htmseek_development" does not exist`. It still does its work. The database they miss is made by the next command, and the lines do not come again.

## The first start

```bash
bin/dev
```

This starts two things: the web server, which shows the pages, and the jobs, which read your sources. Leave the terminal open. ++ctrl+c++ stops both.

Open <http://localhost:3000>.

![The first page of a new installation: no collection is open to visitors, and a link to sign in](../images/first-start.webp)

There is nothing to see yet. Press **Sign in** and use the account you made. HTMseek then offers to make the first collection: go on with [the first tour](../tour.md).

If port 3000 is taken, name another one: `PORT=3001 bin/dev`.

## The next starts

Start LM Studio's server, then `bin/dev` in the folder `htmseek`. [What takes long](time.md) says what to expect from a first reading.

To update HTMseek later, see [Your data, backup and updates](operations.md#updating).
