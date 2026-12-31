# Your data, backup and updates

## Where your data is

| What | Where |
|---|---|
| Collections, sources, documents, statements, names, tags, settings | the PostgreSQL database `htmseek_development` |
| Accounts, and the jobs that wait | two SQLite files, `storage/development.sqlite3` and `storage/development_queue.sqlite3`, in the folder `htmseek` |
| The answers of Ask, and a log of what the robots did | the folder `storage/htmseek` |
| The files of a folder or a vault that you attached | where they were. HTMseek reads them and never changes them |

The three first belong together. A backup of one without the others is of little use.

Two things are kept by your browser, not by HTMseek: the theme, and the height of your pointer. See [Preferences](../using/preferences.md).

## Backup

Stop HTMseek first (++ctrl+c++ in its terminal), so that nothing changes meanwhile. Then, in the folder `htmseek`:

```bash
pg_dump -Fc htmseek_development -f htmseek.dump
tar czf htmseek-storage.tgz storage
```

Keep the two files together, somewhere else than on this disk.

## Bringing a backup back

!!! warning "This replaces what is there now"
    The commands below delete the present database and the present folder `storage`, and put the backup in their place.

With HTMseek stopped, in the folder `htmseek`:

```bash
dropdb htmseek_development
createdb htmseek_development
pg_restore -d htmseek_development htmseek.dump
rm -r storage
tar xzf htmseek-storage.tgz
```

Then start HTMseek again.

## Updating

Make a backup first. Then, with HTMseek stopped, in the folder `htmseek`:

```bash
git pull
bundle install
bin/rails db:prepare
bin/rails htmseek:database
```

| Command | What it does |
|---|---|
| `git pull` | fetches the new version of HTMseek |
| `bundle install` | fetches what the new version needs. The plugins are among it, so this is also what updates a plugin |
| `bin/rails db:prepare` | brings the files of the accounts and the jobs up to date |
| `bin/rails htmseek:database` | brings the tables of the documents up to date. It prints a line for each collection, such as *Kitchen garden notes: 0 links to terms that a document had lost were deleted*, and ends with `htmseek_development is ready.` |

Then start HTMseek with `bin/dev`.

HTMseek does not start with gems that are older than the new version asks for. The message names the gem that is missing; run `bundle install`.

### What an update does again

Your documents and what was read in them stay. An update does not send them through the models again. Some smaller things are done once more:

- **Counts.** `bin/rails htmseek:database` compares what is noted on each document with the document itself and puts right what differs. It names each collection where it did.
- **What a source could not take.** When a plugin comes in a version with another number, each of its sources asks once more for what it refused before: one request for each such page of a website, one look at each such file of a folder.
- **Jobs that waited.** They are kept. Jobs of a kind that the new version no longer has are discarded when the jobs start. The work they stood for is found again by itself.
- **The first visit of each page** is slower once, as the numbers beside the filters are counted anew.

One change makes real work: **another embedding model**. Numbers of two models cannot be compared, so everything that is stored has to be embedded again. HTMseek does not do that by itself. Decide on the embedding model before your first reading, see [Settings](settings.md#the-models).

## Two processes, one time zone

`bin/dev` starts the web server and the jobs together. Both have to run in the same time zone, as a document's date is stored as midnight there. Started together from one terminal, they do.

Run one web server only. The work of the crew in Ask and the proposals of the caretakers live in its memory.

## Not offered now

- **Docker.** The `Dockerfile` is there, and the image does not build ([issue #114](https://github.com/MadBomber/htmseek/issues/114)).
- **A server for others.** HTMseek was built to run on the computer of the person who uses it. Nothing in this manual was tried on a server that others reach.
