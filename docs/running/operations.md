# Backup and production

## What is where

| What | Where |
|---|---|
| Articles, propositions, entities, tags | PostgreSQL, `pubmed_atlas_<environment>` |
| Feeds, accounts, history of readings, jobs | SQLite, `storage/*.sqlite3` |
| Answers of the crew, the run log | `storage/atlas` |

They belong together: back up all three.

## Backup

Stop the application first, so that nothing changes meanwhile.

```bash
pg_dump -Fc pubmed_atlas_development -f atlas.dump
tar czf atlas-storage.tgz storage
```

To bring it back, with the application stopped:

```bash
dropdb pubmed_atlas_development && createdb pubmed_atlas_development
pg_restore -d pubmed_atlas_development atlas.dump
rm -r storage && tar xzf atlas-storage.tgz
```

These last commands replace what is there now.

## Two processes

The **web server** shows the pages. The **jobs** read feeds and articles. `bin/dev` starts both, and stopping one stops the other. Separately they are `bin/rails server` and `bin/jobs`.

You can stop at any time. An article at work goes on where it was after the next start.

## Production

```bash
export RAILS_ENV=production
export ATLAS_DATABASE_URL="postgresql://atlas@localhost/pubmed_atlas_production?sslmode=prefer"
export SOLID_QUEUE_IN_PUMA=1   # the jobs run in the web server

bin/rails db:prepare
bin/rails atlas:database
bin/rails atlas:account EMAIL=you@example.org
bin/rails assets:precompile
bin/rails server
```

- The app needs `config/master.key`, or `RAILS_MASTER_KEY`.
- HTM insists on an encrypted connection to PostgreSQL in production. For a server without SSL, end the address with `?sslmode=prefer` as above.
- Run **one** web process only. The crew's work and the caretakers' proposals live in its memory.
- Put it behind HTTPS before others use it: passwords pass through it.
- Everyone who can reach it can read the atlas and make your computer answer a few questions an hour.

The Dockerfile and `config/deploy.yml` are there but were never tried.
