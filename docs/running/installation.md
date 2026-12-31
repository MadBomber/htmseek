# Installing on a Mac

HTMseek runs on your own computer. You install it from its source, in the Terminal. This page assumes that you can use the Terminal and that [Homebrew](https://brew.sh) is installed.

Only this way of running it is offered now. The Docker image does not build ([issue #114](https://github.com/MadBomber/htmseek/issues/114)), and there is no hosted HTMseek.

The commands are written for zsh, the shell of a new Mac. Several of them add a line to the file `~/.zshrc`. Such a line counts in every Terminal window that you open afterwards, so **open a new window** where the page says so.

## What must be there

| What | Why |
|---|---|
| Ruby 4.1 | HTMseek is written in it. macOS brings Ruby 2.6, which is too old |
| PostgreSQL with the extensions `vector` and `pg_trgm` | holds the documents and all that was read in them |
| [LM Studio](https://lmstudio.ai), with three models | the models that read your documents run in it, on your computer |
| [Poppler](https://poppler.freedesktop.org) | only for PDF files in a folder or a vault |

Install them in this order. Ruby's gems are built against PostgreSQL, so PostgreSQL has to be on the path before `bundle install`.

## Ruby 4.1

Homebrew's own Ruby is version 4.0. To get 4.1, install rbenv, which fetches and builds the version you name:

```bash
brew install rbenv
rbenv init
```

`rbenv init` adds a line to `~/.zshrc`. Open a new Terminal window, then:

```bash
rbenv install 4.1.0
rbenv global 4.1.0
ruby -v
```

`rbenv install` builds Ruby and takes several minutes. The last command must answer with `ruby 4.1.0`.

## PostgreSQL

PostgreSQL and the extension `vector` are two packages. `pg_trgm` comes with PostgreSQL.

```bash
brew install postgresql@18 pgvector
brew services start postgresql@18
```

Homebrew does not put the programs of `postgresql@18` on your path. Without the next line, `psql` answers "command not found", and `bundle install` fails later with "Can't find the 'libpq-fe.h header". Add it:

```bash
echo "export PATH=\"$(brew --prefix postgresql@18)/bin:\$PATH\"" >> ~/.zshrc
```

Open a new Terminal window, and check that both extensions can be had:

```bash
psql -d postgres -c "select name from pg_available_extensions where name in ('vector', 'pg_trgm')"
```

It must list both names. HTMseek turns them on in its own database by itself.

## LM Studio and the models

Install [LM Studio](https://lmstudio.ai) and start it once.

### The program `lms`

LM Studio brings a program for the Terminal, `lms`. It is not on your path at first. On the Mac this manual was written on, it is in `~/.cache/lm-studio/bin`. Let it put itself on the path:

```bash
~/.cache/lm-studio/bin/lms bootstrap
```

Open a new Terminal window. `lms version` must then answer. If the folder is not there, LM Studio's own documentation names `npx lmstudio install-cli` for the same purpose.

### The three models

HTMseek asks LM Studio for each model by an exact name, its identifier. The names are in HTMseek's file `config/models.yml`.

| Search for this in LM Studio | Published by | Identifier HTMseek asks for | Does | Size |
|---|---|---|---|---|
| `nomic-embed-text-v1.5` | nomic-ai | `text-embedding-nomic-embed-text-v1.5` | turns a text into numbers, for the search by meaning | 84 MB |
| `qwen4-35b-a3b-mlx` | lmstudio-community | `qwen4-35b-a3b-mlx` | reads the documents: tags, statements, names. Answers in Ask and makes the caretakers' proposals | 32 GB |
| `gpt-oss-20b` | openai | `openai/gpt-oss-20b` | named for the robots of HTM itself. It was never loaded while this manual was written | 12 GB |

Download them in LM Studio's own window, where you search for a model by its name. For this manual they were there already, so the download was not done again.

The large model decides what computer you need: it has to fit into memory beside everything else. [Settings](settings.md#the-models) says more about the models.

**Check the identifiers.** Start LM Studio's server and list what it serves:

```bash
lms server start
lms server status
curl http://localhost:1234/v1/models
```

`lms server status` must answer `The server is running on port 1234.` The last command lists every model with its `id`. The three identifiers of the table must be among them, letter for letter. If one of yours differs, write your identifier into `config/models.yml`, or into the setting *ask_model* for the model of Ask.

**Context length.** Neither HTMseek nor HTM names a context length that a model must be loaded with. While this manual was written, LM Studio had loaded the large model with 8,192 tokens and the embedding model with 2,048, and every step and question worked. `lms ps` shows the context of each loaded model. HTMseek gives a model at most 8,000 characters of a document at a time.

## Poppler

```bash
brew install poppler
```

It brings the program `pdftotext`, which reads PDF files. Without it HTMseek runs, and PDF files are not read. The manual of [htmseek-files](https://github.com/MadBomber/htmseek-files/blob/main/docs/manual.md) says more.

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

This starts two things: the web server, which shows the pages, and the jobs, which read your sources. Leave the Terminal window open. ++ctrl+c++ stops both.

Open <http://localhost:3000>.

![The first page of a new installation: no collection is open to visitors, and a link to sign in](../images/first-start.webp)

There is nothing to see yet. Press **Sign in** and use the account you made. HTMseek then offers to make the first collection: go on with [the first tour](../tour.md).

If port 3000 is taken, name another one: `PORT=3001 bin/dev`.

## The next starts

Start LM Studio's server with `lms server start`, then `bin/dev` in the folder `htmseek`. [What takes long](time.md) says what to expect from a first reading.

## Which version you have

The Settings page shows it under the list of sections: *HTMseek 0.4.0, htm 0.4.0*. [Your data, backup and updates](operations.md#versions) says what the numbers mean, and how to update.

## What of this page was tried

This manual was written on a Mac where everything above was installed already, so nothing was installed anew.

| Step | How it was checked |
|---|---|
| `psql` and `pg_config` are not found without the path line | a shell with a path of only Homebrew's and the system's folders answered "command not found" for both |
| The path line | written to a scratch file instead of `~/.zshrc` and read into that shell: `psql` was found, and the check of the extensions listed both |
| `bundle install` needs the path line | in such a shell the gem `pg` failed to build with "Can't find the 'libpq-fe.h header"; with PostgreSQL's folder on the path it built |
| `postgresql@18` is not put on the path | `brew info postgresql@18` says so |
| Ruby | `rbenv install --list` offers 4.1.0, and this Mac's Ruby 4.1.0 is rbenv's. `brew install rbenv`, `rbenv init`, `rbenv install` and `rbenv global` were not run |
| `lms` | not found in the bare shell, and it answered by its full path. `lms bootstrap` was not run |
| The models | their identifiers, publishers, sizes and contexts were read from LM Studio. The download was not done |
| `brew install …`, `brew services start …` | not run |
| From `git clone` on | run as printed, on a database of the manual's own |
