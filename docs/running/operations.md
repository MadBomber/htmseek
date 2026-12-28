# Backup and production

## What is where

| What | Where |
|---|---|
| Articles, propositions, entities, tags | PostgreSQL, `htmseek_<environment>` |
| Feeds, accounts, history of readings, jobs | SQLite, `storage/*.sqlite3` |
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
bin/rails db:prepare         # feeds, accounts and jobs
bin/rails htmseek:database   # the memory; does nothing when it is up to date
```

Until the memory is up to date, importing an article fails.

## Two processes

The **web server** shows the pages. The **jobs** read feeds and articles. `bin/dev` starts both, and stopping one stops the other. Separately they are `bin/rails server` and `bin/jobs`.

You can stop at any time. An article at work goes on where it was after the next start.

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

The Dockerfile and `config/deploy.yml` are there but were never tried.
