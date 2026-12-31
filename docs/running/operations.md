# Backup and production

## What is where

| What | Where |
|---|---|
| Collections, sources, articles, propositions, entities, tags | PostgreSQL, `htmseek_<environment>` |
| Accounts, jobs | SQLite, `storage/*.sqlite3` |
| Answers of the crew, the run log | `storage/htmseek` |

They belong together: back up all three.

## Backup

Stop the application first, so that nothing changes meanwhile.

```bash
pg_dump -Fc htmseek_development -f htmseek.dump
tar czf htmseek-storage.tgz storage
```

To bring it back, with the application stopped:

```bash
dropdb htmseek_development && createdb htmseek_development
pg_restore -d htmseek_development htmseek.dump
rm -r storage && tar xzf htmseek-storage.tgz
```

These last commands replace what is there now.

## After an update

A newer HTMseek may bring a newer htm, and htm may bring changes to the memory's tables. With the application stopped, after a backup:

```bash
bundle install
bin/rails db:prepare         # accounts and jobs
bin/rails htmseek:database   # the memory; does nothing when it is up to date
```

`htmseek:database` also compares what is written on the memories with the documents, and puts right what differs. It names each collection where it did. Otherwise the search may count wrong.

Until the memory is up to date, importing an article fails. The jobs that still wait are kept. Those of a kind that the new version does not have are discarded when the jobs start, which the log says; what they were for is found again.

## Two processes

The **web server** shows the pages. The **jobs** read sources and articles. `bin/dev` starts both, and stopping one stops the other. Separately they are `bin/rails server` and `bin/jobs`.

Both have to run in the **same time zone** (`TZ`), as a document's date is stored as midnight there. If they don't, documents of 1 January count in the year before. Each says so in the log when it starts.

You can stop at any time. Nothing is lost, even when the jobs are killed: ten minutes after they start again, and once a day, HTMseek looks for steps that were not done and does them. A step whose job is lost again after three more tries is given up and shows as failed on the page [Jobs](jobs.md), as it may be what kills the jobs.

Before HTMseek kept a record of failed steps, a search for relations could fail without a trace. Such a document cannot be told from one that has no relations, so nothing finds it, and "Run again" does not either.

## Production

```bash
export RAILS_ENV=production
export HTMSEEK_DATABASE_URL="postgresql://htmseek@localhost/htmseek_production?sslmode=prefer"
export SOLID_QUEUE_IN_PUMA=1   # the jobs run in the web server

bin/rails db:prepare
bin/rails htmseek:database
bin/rails htmseek:account EMAIL=you@example.org
bin/rails assets:precompile
bin/rails server
```

- The app needs `config/master.key`, or `RAILS_MASTER_KEY`.
- HTM insists on an encrypted connection to PostgreSQL in production. For a server without SSL, end the address with `?sslmode=prefer` as above.
- Run **one** web process only. The crew's work and the caretakers' proposals live in its memory.
- Put it behind HTTPS before others use it: passwords pass through it.
- Everyone who can reach it can read HTMseek and make your computer answer a few questions an hour.

The Dockerfile and `config/deploy.yml` are there but were never used. The image does not build as it is (tried on 2026-12-30): `bundle install` stops at `tiktoken_ruby`, a gem that HTM needs and that is compiled with Rust, which the image does not have. [Plugins](../managing/plugins.md#in-a-docker-image) says how an image gets plugins of your own once it builds.
