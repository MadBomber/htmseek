# Moving from pubmed_atlas

This page is for you if you have a working `pubmed_atlas` and want to go on with it as HTMseek. Your articles, their memories, your feeds and your accounts come along.

The way described here works on copies. Your old folder and your old database stay as they are.

## What changes

| Before | Now |
|---|---|
| PubMed Atlas | HTMseek |
| Repository `MadBomber/pubmed_atlas` | `MadBomber/htmseek`, branch `develop` |
| Folder `pubmed_atlas` | `htmseek` |
| PostgreSQL database `pubmed_atlas_<environment>` | `htmseek_<environment>` |
| Crew's answers in `storage/atlas` | `storage/htmseek` |
| Feeds and articles in SQLite | Sources and documents of a **collection**, in PostgreSQL |
| One set of pages | One set for each collection, at `/c/<collection>` |
| PubMed built in | PubMed is a **plugin**, the gem `htmseek-pubmed`, which `bundle install` fetches with the biomedical domain it needs (see [Plugins](../managing/plugins.md#installing-a-plugin)) |
| `bin/rails atlas:…` | `bin/rails htmseek:…` |

**Database name.** It is `<service>_<environment>`. The service is `htmseek` unless `HTMSEEK_SERVICE_NAME` names another.

**Collections.** A collection is a namespace of HTM. What you have becomes the collection **Down syndrome research**. It is public, and its domain is biomedical. Your memories stay in the namespace `default`, with the same numbers. Answers you kept stay in the namespace `atlas`.

**Addresses.** The collection is at `/c/down-syndrome-research`. Its views follow the `#`, such as `/c/down-syndrome-research#/search/graph`. Its sources, formerly the feeds, are at `/c/down-syndrome-research/sources`. The old `/feeds` leads there. What was at `/api/…` and `/export/graph.html` is now below `/c/<collection>/`.

### Environment variables

The `ATLAS_…` names are no longer read. Nothing warns you. Rename those you set, in your shell, `.envrc` or service files.

| Old | New |
|---|---|
| `ATLAS_DATABASE_URL` | `HTMSEEK_DATABASE_URL` |
| `ATLAS_SERVICE_NAME` | `HTMSEEK_SERVICE_NAME` |
| `ATLAS_MODEL` | `HTMSEEK_MODEL` |
| `ATLAS_PARALLEL` | `HTMSEEK_PARALLEL` |
| `ATLAS_PROVIDER` | `HTMSEEK_PROVIDER` |
| `ATLAS_STORAGE` | `HTMSEEK_STORAGE` |
| `ATLAS_HTM_PATH` | `HTMSEEK_HTM_PATH` |

If `HTMSEEK_DATABASE_URL` is set, it decides which database is used. Its database name must be `<service>_<environment>`. Make sure it does not still point at the old database.

### Accounts

Accounts get a new mark: administrator. Only an administrator may change the settings. All accounts that exist now become administrators.

To take that away from one:

```bash
bin/rails htmseek:account EMAIL=someone@example.org ADMIN=no
```

This also asks for a password, sets it, and signs that account out.

## What you need

- What [Installation](installation.md) lists: Ruby 4.1, PostgreSQL with `vector` and `pg_trgm`, LM Studio with the models.
- The same PostgreSQL server that holds your old database.
- Room on the disk for a second copy of the database and of `storage/`.

## 1. Stop and back up

Stop the old application: the web server and the jobs.

The commands below start in the folder that holds `pubmed_atlas`. They assume the environment `development`.

```bash
pg_dump -Fc pubmed_atlas_development -f pubmed_atlas.dump
tar czf pubmed_atlas-storage.tgz -C pubmed_atlas storage
git -C pubmed_atlas rev-parse HEAD > pubmed_atlas.commit
```

The last line notes which version you ran.

## 2. Make the new folder

```bash
git clone https://github.com/MadBomber/htmseek.git
cp -R pubmed_atlas/storage/. htmseek/storage/
mv htmseek/storage/atlas htmseek/storage/htmseek
```

The `mv` brings the crew's answers and the run log to their new place. Do it before you start HTMseek. Leave it out if you have no `storage/atlas`. Do not run it if `htmseek/storage/htmseek` is there already, or `atlas` ends up inside it.

Copy these too, if you have them:

- `config/master.key`
- your changes to `config/models.yml` or `config/queue.yml`, made again by hand in the new files

!!! warning "A `config/queue.yml` of your own"
    It needs a worker for each of the queues `htm`, `readings` and `solid_queue_recurring`, besides `import`, `feeds` and `default`. Take the file that HTMseek brings as your model. Without these, the models never read anything, no source is read, and finished jobs are never cleared. The Sources page names the queues that no worker takes.

    Sources had no queue of their own until December 2026. If your file is older, add this under `workers:` and start the jobs again:

    ```yaml
        - queues: readings # what is asked of the sources
          threads: 2
          polling_interval: 1
    ```

## 3. Copy the database

First look whether there is a database of the new name already:

```bash
psql -lqt | cut -d'|' -f1 | grep htmseek
```

If `htmseek_development` is not listed, copy the old one:

```bash
createdb -T pubmed_atlas_development htmseek_development
```

This works only while nothing is connected to the old database. If it refuses, restore the dump instead:

```bash
createdb htmseek_development
pg_restore -d htmseek_development pubmed_atlas.dump
```

If `htmseek_development` is listed and you do not know what is in it, leave it alone. Pick another service name, say `htmseekcopy`:

```bash
export HTMSEEK_SERVICE_NAME=htmseekcopy
createdb -T pubmed_atlas_development htmseekcopy_development
```

Then every HTMseek command needs that variable, `bin/dev` too. Read `htmseekcopy_development` wherever this page says `htmseek_development`.

!!! danger "Copy first, then run the commands"
    `htmseek:database` makes an empty database if there is none. `htmseek:adopt` then finds no memories, and says of every article that it "has no memory any more". If that happens, you are on the wrong database. See [Going back](#going-back) and start again at this step.

## 4. Upgrade the copy

`htmseek:adopt` is a command of the plugin `htmseek-pubmed`, not of HTMseek itself. The plugin must be in the installation, with `htmseek-biomedical`, which it needs. Both are in the `Gemfile` as it comes, and `bundle install` fetches them; do not leave them out with `HTMSEEK_PLUGINS`. Without the plugin the third command answers that it does not know the task.

Run these in this order:

```bash
cd htmseek
bundle install
bin/rails db:prepare         # accounts and jobs (SQLite)
bin/rails htmseek:database   # the memory's tables (PostgreSQL)
bin/rails htmseek:adopt      # feeds and articles become the collection
```

`db:prepare` adds the administrator mark to the accounts.

`htmseek:database` brings HTM's tables up to date and adds those of HTMseek. It lists the migrations it runs, and ends with:

```text
htmseek_development is ready.
```

`htmseek:adopt` reads the feeds and articles from `storage/development.sqlite3`. It only reads that file. It ends with something like this; your numbers will differ:

```text
From storage/development.sqlite3 into htmseek_development, in 0.4 s.
New: 3 sources, 471 documents, 574 listings, 4 readings.
Pages of the crew that were moved: 12.
```

| Word | Is |
|---|---|
| sources | your feeds |
| documents | your articles |
| listings | which source lists which document |
| readings | the past readings of the feeds |
| pages of the crew | the answers in `storage/htmseek/pages` |

You may also see these lines:

`PMID … has the same text as another article, and shares its memory …`
:   Both are kept as documents. One has a new number. A search finds one of the two, so it may count one less than the page of the source, which says so.

`PMID … has no memory any more, and waits to be imported again.`
:   Fine for a few. If it names every article, you are on the wrong database.

`Nothing was taken over. The collection "…" was made by hand …`
:   A collection of that name or address is in the way. The message shows the command that renames it. Then run `htmseek:adopt` again.

`htmseek:adopt` also writes beside each memory when its article is from and which sources list it. The years and the sources of a search are counted by that. For a collection that was taken over by an earlier version, `htmseek:database` does it, and says `Down syndrome research: 470 memories were brought in line with their documents.`

!!! warning "Taken over by an earlier version?"
    Run `htmseek:adopt` again before you forget or remove an article, or detach a source. Earlier versions left some of what the old application knew, such as where an author works, only beside the memory. `htmseek:adopt` brings it into the article. When an article is forgotten, all that is beside its memory goes, but for HTM's own notes.

You can run `htmseek:adopt` again. What is there already is left alone, and the second time it says `New: 0 sources, 0 documents, 0 listings, 0 readings.`

If your SQLite file is elsewhere, name it: `bin/rails htmseek:adopt FROM=path/to/development.sqlite3`.

## 5. Check

Do this before you start the jobs.

**Count.** Compare the old tables with the new ones:

```bash
sqlite3 -readonly storage/development.sqlite3 \
  "SELECT count(*) FROM feeds; SELECT count(*) FROM articles; SELECT count(*) FROM feed_articles; SELECT count(*) FROM feed_runs;"
psql -d htmseek_development \
  -c "SELECT count(*) FROM htmseek_sources" -c "SELECT count(*) FROM htmseek_documents" \
  -c "SELECT count(*) FROM htmseek_listings" -c "SELECT count(*) FROM htmseek_readings"
```

The four pairs of numbers should be equal.

**Shared documents.** An article that several feeds list is one document with one memory:

```bash
psql -d htmseek_development -c "
  SELECT d.key, count(DISTINCT l.source_id) AS sources, count(DISTINCT p.node_id) AS memories
  FROM htmseek_documents d
  JOIN htmseek_listings l ON l.document_id = d.id
  JOIN htmseek_versions v ON v.document_id = d.id AND v.current
  JOIN htmseek_pieces p ON p.version_id = v.id
  GROUP BY d.id, d.key
  HAVING count(DISTINCT l.source_id) > 1"
```

Every row should show `1` under `memories`. No rows means that no two of your feeds share an article.

**Crew's answers.** They are now in the collection's own folder:

```bash
ls storage/htmseek/pages/down-syndrome-research
```

**Look.** Start only the web server, so that nothing is fetched or read yet:

```bash
bin/rails server
```

Open <http://localhost:3000/c/down-syndrome-research>. Sign in with your old account. Look at the views, the Sources page and your kept answers. The Sources page says "Nothing does the work". That is expected now. If you set `SOLID_QUEUE_IN_PUMA`, unset it for this step, or the web server runs the jobs too.

## 6. Start

Stop the web server. Start LM Studio. Then:

```bash
bin/dev
```

From now on HTMseek works by itself:

- Sources that are due are read from PubMed, and new articles are imported.
- Jobs that still wait under a name the new version does not have are discarded. The log says how many.
- Ten minutes after the start, and once a day, HTMseek looks for steps that are not done and asks the models to do them. This may include old articles.

Keep the old folder, the old database and the dump until you are sure.

## Going back

Stop HTMseek. Start your old application in its old folder. It still has its own database and files. What HTMseek has done since the copy is not in them.

!!! warning "The commands of this section destroy what is there"
    `dropdb` and `rm -rf` delete a database and a folder for good. Before you run any of them, check that the dump and the archive exist and can be read:

    ```bash
    pg_restore --list pubmed_atlas.dump > /dev/null && tar -tzf pubmed_atlas-storage.tgz > /dev/null && echo "Both can be read."
    ```

    Go on only if it answers `Both can be read.`

To throw the copy away, and only the copy:

```bash
dropdb htmseek_development
rm -rf htmseek
```

The upgrade cannot be undone in place: the migrations have no way down. If you upgraded your only database, restore the dump into an empty one, restore `storage/`, and go back to the old version:

```bash
dropdb pubmed_atlas_development
createdb pubmed_atlas_development
pg_restore -d pubmed_atlas_development pubmed_atlas.dump
rm -rf pubmed_atlas/storage
tar xzf pubmed_atlas-storage.tgz -C pubmed_atlas
git -C pubmed_atlas checkout "$(cat pubmed_atlas.commit)"
```

## Keeping the old database name

You can upgrade `pubmed_atlas_development` itself instead of a copy. Set this for every command, and leave out step 3:

```bash
export HTMSEEK_SERVICE_NAME=pubmed_atlas
```

Then only the dump takes you back.

## Known limits

- The collection is always called **Down syndrome research**, is public, and is biomedical, whatever your feeds search for.
- What the old application adds after you copied is not carried over. Stop it for good once you start HTMseek.
- The old tables of feeds and articles are left in the SQLite file.
- For `production`, the names end in `_production`, the SQLite file is `storage/production.sqlite3`, and every command needs `RAILS_ENV=production`. The manual has no page on running in production. This move was not tried in production, and the Dockerfile and `config/deploy.yml` were never tried.
