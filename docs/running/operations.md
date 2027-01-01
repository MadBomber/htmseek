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

Stop HTMseek first (++ctrl+c++ in its Terminal window), so that nothing changes meanwhile. Then, in the folder `htmseek`:

```bash
db=htmseek_development
stamp=$(date +%Y%m%d-%H%M%S)
mkdir -p ~/htmseek-backups
pg_dump -Fc "$db" -f ~/htmseek-backups/htmseek-$stamp.dump
tar czf ~/htmseek-backups/htmseek-storage-$stamp.tgz storage
ls -l ~/htmseek-backups
```

Each backup is two files with the same date and time in their names, such as `htmseek-20261231-120000.dump` and `htmseek-storage-20261231-120000.tgz`. An earlier backup is not overwritten.

They go to the folder `htmseek-backups` in your home folder, outside the folder `htmseek`, so that `git` does not see them and an update cannot touch them. That folder is on the same disk as your data. Copy it to another disk as well; a backup beside the original does not survive the disk.

If your database has another name, because `HTMSEEK_SERVICE_NAME` is set, write that name in the first line.

## Bringing a backup back

The backup is first checked, then restored into a database of its own. What you have now is only moved aside. It is deleted in the last step, by you, after you have seen that the restored data is right.

With HTMseek stopped, in the folder `htmseek`:

**1. Name the two files, and check that both can be read.**

```bash
db=htmseek_development
dump=~/htmseek-backups/htmseek-20261231-120000.dump
archive=~/htmseek-backups/htmseek-storage-20261231-120000.tgz
pg_restore --list "$dump" > /dev/null && tar -tzf "$archive" > /dev/null && echo "Both can be read."
```

Use the names of your own two files. **Go on only if the last line answers `Both can be read.`** If it names an error instead, a file is missing or damaged, and nothing has been changed.

**2. Restore into a new database.**

```bash
createdb "${db}_restored" && pg_restore -d "${db}_restored" "$dump" && echo "Restored."
```

Go on only if it answers `Restored.` If it does not, remove the half-made database with `dropdb "${db}_restored"`; your present data is untouched.

**3. Move the present data aside, and put the restored data in its place.**

```bash
stamp=$(date +%Y%m%d-%H%M%S)
psql -d postgres -c "alter database \"$db\" rename to \"${db}_before_$stamp\""
psql -d postgres -c "alter database \"${db}_restored\" rename to \"$db\""
mv storage ~/htmseek-backups/storage-before-$stamp
tar xzf "$archive"
```

**4. Start HTMseek and look.** Open your collections and a document.

**5. Delete what was moved aside**, when the restored data is right:

!!! warning "This deletes data for good"
    The two commands below delete the database and the folder `storage` as they were before the restore. Nothing brings them back.

```bash
dropdb "${db}_before_$stamp"
rm -r ~/htmseek-backups/storage-before-$stamp
```

Run them in the same Terminal window as step 3, which still knows `$db` and `$stamp`. In another window, look up the two names first: `psql -l` lists the databases, and `ls ~/htmseek-backups` the folders.

If the restored data is not right, go the other way: stop HTMseek, rename the two databases back, and move the folder `storage` back.

## Versions

The Settings page shows the version under the list of sections: *HTMseek 0.4.0, htm 0.4.1*. The file `CHANGELOG.md` in the folder `htmseek` says what each version brought.

A version has three numbers. The first two are shared:

- HTMseek's first two numbers are those of **htm**, the memory it runs on. HTMseek 0.4 runs on htm 0.4.
- A plugin's first two numbers are those of **HTMseek**. A plugin 0.4 is for HTMseek 0.4.
- The third number is each one's own.

## Updating

Make a backup first. Then, with HTMseek stopped, in the folder `htmseek`:

```bash
git pull
bundle install
bin/rails htmseek:database
bin/rails db:prepare
```

| Command | What it does |
|---|---|
| `git pull` | fetches the new version of HTMseek |
| `bundle install` | fetches what the new version needs. The plugins are among it, so this is also what updates a plugin |
| `bin/rails htmseek:database` | brings the tables of the documents up to date. It prints a line for each collection, such as *Kitchen garden notes: 0 links to terms that a document had lost were deleted*, and ends with `htmseek_development is ready.` |
| `bin/rails db:prepare` | brings the files of the accounts and the jobs up to date |

Then start HTMseek with `bin/dev`, and **reload every HTMseek page that is open in your browser**. A page that was open during the update can go on with the scripts of the old version until it is reloaded.

HTMseek does not start with gems that are older than the new version asks for. The message names the gem that is missing; run `bundle install`.

### When a plugin does not fit

HTMseek does not start with a plugin whose first two numbers are not its own. It names the plugin, both versions and which way the plugin is off, and ends with *Nothing was started.* Nothing is changed by this: no document, no source.

**The plugin is older.** This is what you see when `bundle install` was left out after `git pull`, or did not fetch that plugin:

```
htmseek-web is version 0.3.2, older than this HTMseek, 0.4.0: a plugin is made for one HTMseek and has its first two numbers, 0.4. Get the one for this HTMseek with `bundle update htmseek-web`. Nothing was started.
```

Run the command it names, `bundle update htmseek-web`, then start again.

**The plugin is newer.** With the six plugins that come with HTMseek this does not happen: the `Gemfile` holds them to its first two numbers. A plugin that you added by its repository comes in its newest state, so a `bundle update` on an HTMseek that was not updated itself can fetch one for the next HTMseek:

```
htmseek-pages is version 0.5.0, newer than this HTMseek, 0.4.0: a plugin is made for one HTMseek and has its first two numbers, 0.4. Update HTMseek, or go back to the plugins that came with it: `git checkout Gemfile.lock && bundle install`. Nothing was started.
```

Either update HTMseek, as described above, or go back to the plugins that came with your HTMseek: `git checkout Gemfile.lock`, then `bundle install`. Running `bundle update` again fetches the same plugins again.

Starting without the plugin (`HTMSEEK_PLUGINS=plugins:-web`) also works, for a plugin that no other one needs. Without `htmseek-biomedical` or `htmseek-files` alone, HTMseek stops because `htmseek-pubmed` or `htmseek-obsidian` needs it. See [Plugins](../managing/plugins.md#what-htmseek_plugins-says).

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

- **Docker.** The image builds and runs, and what was tried with it is [below](#what-was-tried-with-docker). That is too little to offer it.
- **A server for others.** HTMseek was built to run on the computer of the person who uses it. Nothing in this manual was tried on a server that others reach.

### What was tried with Docker

These commands were run on a Mac with an M2 processor, in the folder `htmseek`. The image was built in about two minutes and has 480 MB.

```bash
docker build -t htmseek .
docker network create htmseek

password=$(openssl rand -hex 16)
cat > .env.docker <<END
POSTGRES_PASSWORD=$password
HTMSEEK_DATABASE_URL=postgresql://postgres:$password@htmseek-db:5432/htmseek_production?sslmode=disable
SECRET_KEY_BASE=$(openssl rand -hex 64)
SOLID_QUEUE_IN_PUMA=1
END

docker run -d --name htmseek-db --network htmseek --env-file .env.docker \
  -v htmseek_postgres:/var/lib/postgresql/data pgvector/pgvector:pg17
until docker exec htmseek-db pg_isready -h 127.0.0.1 -U postgres; do sleep 1; done

docker run -d --name htmseek --network htmseek --env-file .env.docker \
  -v htmseek_storage:/rails/storage -p 127.0.0.1:3080:80 htmseek
docker exec -it htmseek bin/rails htmseek:account EMAIL=you@example.org
```

HTMseek is then at <http://localhost:3080>. It makes its databases when it starts, and stops if PostgreSQL does not answer yet: that is what the line with `until` waits for.

- **Keep `.env.docker`.** It holds the password of the database. Neither git nor the image takes it in.
- **`sslmode=disable`** is there because this PostgreSQL has no SSL, and HTMseek asks for it in production.
- **Your data is in the two volumes**, `htmseek_postgres` and `htmseek_storage`. A container that is replaced by a new one keeps it.
- **Tried:** signing in, a collection, a source that was read, and a [plugin of one's own](../managing/plugins.md#in-a-docker-image).
- **Not tried:** the models, so nothing that was read went further than *waiting*. LM Studio is not at `localhost` for a container; `HTM_PROVIDERS__LMS__URL` says where it is. Backup, updating from an older version, and `config/deploy.yml` were not tried either.
