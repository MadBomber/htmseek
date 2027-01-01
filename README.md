# HTMseek

<img src="docs/images/logo.svg" alt="Atlas, his body a chromosome, carries a globe of linked knowledge" width="260" align="right">

Reads documents from the sources you name, such as PubMed searches, into a memory, [HTM](https://github.com/MadBomber/htm), and lets you search it: results, their distributions, a graph of what they share, and a crew of robots that answers questions with sources.

| Page | What it is for | Who |
|---|---|---|
| Start, Search, Distributions, Graph | looking around | everyone |
| Ask | a question, answered from the documents | everyone; without an account 5 an hour |
| Memory | what HTM's caretakers would tidy up | with an account |
| Collections | documents that are read, searched and drawn together, apart from all others | everyone; private ones and new ones with an account |
| Sources | what fills a collection, such as PubMed searches | with an account |

Read the [user's manual](https://madbomber.github.io/htmseek/). Its source is in `docs/`; `asgard doc build` builds it and fails on a broken link, `mkdocs serve` shows it locally (needs [Material for MkDocs](https://squidfunk.github.io/mkdocs-material/)).

## Requirements

- Ruby 4.1
- PostgreSQL with the `vector` and `pg_trgm` extensions
- [LM Studio](https://lmstudio.ai) serving on port 1234, with the models named in `config/models.yml`. The models run locally; only the sources and the enrichers of the plugins ask over the network, such as PubMed's.

## Setup

In the htm_project, `asgard dev` chooses `Gemfile.local`, which takes htm from `../htm`. Otherwise htm is the released gem from rubygems.org.

```bash
bundle install
bin/rails htmseek:database                      # the memory and its collections: PostgreSQL, empty. First: the application opens it when it starts
bin/rails db:prepare                            # accounts and jobs: SQLite
bin/rails htmseek:account EMAIL=you@example.org # asks for a password
bin/dev                                       # web server and jobs, http://localhost:3000
```

Sign in, make a collection, and add a source to it. On PubMed: search, choose "Create RSS" under the search box, set the number of items, copy the link.

### Coming from PubMed Atlas

HTMseek was PubMed Atlas (`pubmed_atlas`) before it had this name. That application kept its feeds and articles in SQLite. [Moving from pubmed_atlas](docs/running/moving.md) is the full procedure, with backup, checks and the way back. Follow it; what differs, in short:

- The database `pubmed_atlas_<env>` is now `htmseek_<env>`. Copy it to the new name before you run anything, or `htmseek:database` makes an empty one.
- The crew's answers moved: `mv storage/atlas storage/htmseek`.
- The `ATLAS_*` variables are ignored. They are now `HTMSEEK_*`.

Then:

```bash
bin/rails htmseek:database   # brings the memory's tables up to date and adds those of the collections
bin/rails db:prepare         # accounts and jobs
bin/rails htmseek:adopt      # feeds and articles become the collection "Down syndrome research"
```

If you did this with an earlier version, run both commands once more, before the jobs are started: `adopt` puts right what that version left otherwise, and says what. It takes nothing over twice.

### Memories of the htm command

What `htm remember` and `htm files load_dir` wrote is no document, so no search finds it. Attach a source of the kind **Memories of HTM** with its namespace, usually `default`; see `docs/managing/sources.md`. The command must use the same database, as below for MeSH.

### MeSH headings

PubMed's subject headings are added as tags once MeSH is in the database. With `htm-cli`, and [desc2026.gz](https://nlmpubs.nlm.nih.gov/projects/mesh/MESH_FILES/xmlmesh/desc2026.gz) downloaded:

```bash
HTM_ENV=development HTM_SERVICE__NAME=htmseek \
HTM_DATABASE__URL=postgresql://localhost/htmseek_development \
  htm domains import mesh desc2026.gz --as vocabulary --name mesh
```

## How the import works

1. Every minute `TickJob` looks which sources are due. `ReadSourceJob` has the plugin of the source list what is there. New documents are stored, up to the source's limit; the rest come with the next reading. Changed ones are fetched and compared.
2. A document is known by its key, such as the PubMed number. If the collection has it already, from any source, it is only linked to this source as well.
3. What becomes of a changed document (*keep a version* or *replace*) and of a deleted one (*keep* or *forget*) is a setting of each source. If more than half of a source's documents are missing at once, or all, nothing is taken for gone until a person says so on the Sources page. What a person forgot is never brought back by a source.
4. `ImportNextDocumentJob` puts the documents that wait into the memory, one after the other. That takes moments, and from then on a document is found by its words.
5. What the models do with it are jobs of their own, in the queue `htm`: embedding, tags, propositions, entities, and the relations between memories. The quick steps of all documents come before the slow ones of the first. The setting `htm_threads` says how many are done at once.
6. `FindEnrichingJob` looks what the enrichers of the plugins have still to do, and again every hour; an `EnrichJob` asks about one batch. PubMed adds headings weeks after an article appears, so it is asked again every day.

How far a document is, is written down nowhere: `Pipeline` works it out from what each step left behind, for the whole collection, a source or one document.

What can go wrong:

- **LM Studio does not answer:** no document is taken and the steps wait, the Sources page says so, and it is tried again every five minutes.
- **A step fails:** what may pass is tried again up to five times over half an hour. Then the document is listed as failed with the step, the reason and a button to try again. `SweepJob` tries those again that failed because no model answered, on three days at most. After that a person has to press the button.
- **The jobs are stopped in the middle, or killed:** `SweepJob` asks for the steps that got lost, ten minutes after the next start and once a day.
- **Many documents arrive:** the views are read anew every few seconds at most (`Collection#changed!`). The last change is never left out.
- **An installation has a `config/queue.yml` of its own that is older:** the Sources page names the queues that no worker takes.
- **An enricher cannot cope with one document of a batch:** it is asked about each alone, and only that one counts as failed.

A paused source is not read, and its waiting articles are left alone. Removing a source keeps its articles.

## Settings

| Variable | Meaning |
|---|---|
| `HTMSEEK_DATABASE_URL` | another PostgreSQL server or user. HTM insists on the database name `<service>_<environment>` |
| `HTMSEEK_SERVICE_NAME` | the memory's service name, and so the start of its database's name; default `htmseek` |
| `HTM_PROVIDERS__LMS__URL` | LM Studio elsewhere, default `http://localhost:1234/v1` |
| `HTMSEEK_MODEL`, `HTMSEEK_PARALLEL` | the crew's model, and how many robots may ask it at once (1 to 4) |

The models that read the articles are in `config/models.yml`. Another embedding model needs all embeddings made anew.

## Tests

```bash
RAILS_ENV=test bin/rails htmseek:database   # once
bin/rails test
```

Every run starts by filling the test database with `test/fixtures/memory`: 43 articles with all that HTM made of them, in under a second. A test database that holds anything else is left alone, and the run says so. No test asks PubMed or a model. `bundle exec minitest`, which the quality gate runs, is the same suite.

The tests need Google Chrome: those in `test/browser` and one file that `htmseek-authors` brings (`test/installed/browser_test.rb`) use the search page in a real browser without a window. Selenium finds Chrome and fetches the driver that fits it. Where Chrome does not start, the first of these tests fails and says so, and the others are skipped. `HTMSEEK_BROWSER_TESTS=no bin/rails test` leaves them out: they are counted as skipped in the last line of the run, and the search page is not tested then.

Where documents come from and how they are read is a matter of the plugins; the core knows nothing of PubMed or medicine. A plugin is a gem of its own that the `Gemfile` names in its group `plugins` ([htmseek-web](https://github.com/MadBomber/htmseek-web), [htmseek-biomedical](https://github.com/MadBomber/htmseek-biomedical), [htmseek-pubmed](https://github.com/MadBomber/htmseek-pubmed), [htmseek-files](https://github.com/MadBomber/htmseek-files), [htmseek-obsidian](https://github.com/MadBomber/htmseek-obsidian) and [htmseek-authors](https://github.com/MadBomber/htmseek-authors)), or a folder in `plugins/`, which is empty as HTMseek comes and is for plugins of your own. `bundle install` fetches the gems; `docs/managing/plugins.md` says how an installation adds others or leaves one out with `HTMSEEK_PLUGINS`, in which the word `plugins` stands for all of them. The core's tests pass without any of them, with only the made-up plugins in `test/fixtures/plugins`. What needs the real ones is in `test/plugins`: a plugin's own tests in `test/plugins/<name>`, or in its gem's repository when it is a gem. The gem also brings the tests that need HTMseek with it installed, in `test/installed`: `test/plugins/installed_test.rb` runs those of every plugin that is loaded, and they are skipped when the gem is tested on its own.

```bash
bin/rails htmseek:test:core      # the core's tests with the made-up plugins, then the pages without any; not beside another run
bin/rails htmseek:test:sources   # the core's tests and a source's own with that source as the only real plugin, beside the plugins it declares it needs (pubmed with biomedical, obsidian with files), for pubmed, web, files and obsidian in turn; one line for each. `htmseek:test:source[web]` is one of them. For a source that is a gem, its own tests are those that the gem brings, in the version that `Gemfile.lock` names
bin/rails htmseek:test:gems      # the own tests of every plugin that is a gem of the bundle, in the revision that `Gemfile.lock` names; one line, `Plugin gems: ...`
bin/rails "htmseek:test:plugin[../htmseek-web]"   # the own tests of the plugin in that folder, such as a checkout of its gem; `htmseek:test:source[web,../htmseek-web]` is its set with the source from there
bin/rails "htmseek:test:installed[../htmseek-biomedical]"   # the tests that the plugin brings for HTMseek with it installed (its `test/installed`), with the plugin from the folder beside all that comes with HTMseek; for a plugin that is no source and so has no set
```

`asgard quality` runs them one after the other, as "Test", "Core Alone" and "Plugin Gems"; the first two have a bar that says how far they are. `asgard plugin_gems_check` runs the three and nothing else.

### Several processes

The suite runs in four processes. `HTMSEEK_TEST_WORKERS` says another number; `HTMSEEK_TEST_WORKERS=1` is one process with the database of the service name, as it was before. A run of fewer than 50 tests stays in one process too.

```bash
HTMSEEK_TEST_WORKERS=1 bin/rails test            # one process
RAILS_ENV=test bin/rails htmseek:test:workers    # what the workers have left: their databases and files; DROP=1 removes them, never beside a run
```

- Each worker has a memory of its own, `<service>_w<number>_test` beside `<service>_test`, and SQLite files of its own, `storage/test.sqlite3_<number>`. They are made when they are missing, kept for the next run, and filled anew at the start of every run. A service name that ends in `_w<number>` is refused, because it is a worker's.
- One run at a time for a service name and for a checkout, as before: the lock is the run's, and its workers have it with it. `db:prepare`, `db:test:prepare`, `htmseek:database` and `htmseek:fixture:load` end with a sentence instead of changing the tests' databases beside a run; `db:prepare` of the development changes them too, and `SKIP_TEST_DATABASE=1` leaves them out. A run that is killed leaves nothing locked, and so does one whose worker is killed: the test that worker had is an error, "result not reported", and the others go on.
- Each worker that gets a browser test starts a Chrome and a server of its own, on a port that is free.
- What fails is in `tmp/test_failures.log`, one entry for a run, with the number of workers and the worker of each failure.

**To run a failure again.** Which tests a worker gets is another matter in every run, so the seed alone does not bring back what a worker did. The entry names a file in `tmp/test_orders` with the tests that worker ran, in its order, up to its last failure:

```bash
HTMSEEK_TEST_REPLAY=tmp/test_orders/20261228-201500-seed-33950-worker-2.txt SEED=33950 bundle exec minitest
```

That runs exactly those tests in that order in one process, with the database of the service name. Use the command and the `HTMSEEK_PLUGINS` of the run that failed (`bin/rails test` with its files for Core Alone). It brings back a failure that comes from what an earlier test of the same worker left behind. It does not bring back one that needs two processes at the same moment, or a machine that is as busy as it was. A run with `HTMSEEK_TEST_WORKERS=1` is brought back by its seed alone, as before.

### The tests of a change

While you work on a branch you need not run the whole suite before every commit. [minitest-changed](https://github.com/MadBomber/minitest-changed) runs the test files that your change can affect. It does not replace the whole suite: `asgard quality`, with all the tests and Core Alone, runs on `develop` at the end of a phase.

```bash
minitest-changed record                     # once in a new checkout: the whole suite, and the map of it
minitest-changed predict --format explain   # what changed, which test files that selects, and why
minitest-changed run                        # runs them
```

- **The map.** `record` runs the suite once, in its several processes, and notes which Ruby files each test file ran and which lines ran before the first test. It writes `tmp/minitest-changed/map.json`, which git ignores: the map is yours and is never committed. The run must end with 0 failures and 0 errors. It takes about two minutes, a little longer than a plain run.
- **What is compared.** Your working tree with the commit the map was recorded at, committed or not. So the selection grows as the branch grows, and never shrinks.
- **Record anew** after you merge `develop` into your branch. Until then every change that `develop` brought counts as yours, and `test/test_helper.rb` or `Gemfile.lock` among them selects everything.
- **Commit** when `run` ends with 0 failures and 0 errors.

**When everything is selected.** The tool then runs the whole suite. That is its answer, not a fault; do not work around it.

- A file that selects everything by name (`full_suite_on` in `.minitest-changed.yml`): the Gemfile and its lock, `test/test_helper.rb`, `config/` but the routes, a plugin's `config/`, `db/`, `test/fixtures/`, `bin/`.
- A changed line that ran before the first test: a constant, on whichever of its lines, the body of a class, a `def` line, and so a method that is written on one line. This is the most frequent reason: of the last 200 commits on the branches, 94 selected everything, 73 of them for such a line; the other 106 selected 2 in a hundred of the tests at the median.
- A file that neither the map nor `.minitest-changed.yml` knows: a new file, or one that is not Ruby and has no rule.
- No map, or more than 200 changed files.

**What the map cannot see** is said in `.minitest-changed.yml`, with the reason for each entry. A template or a route selects the tests that render pages or ask the routes; a script or a style sheet selects the browser tests and the Ruby tests that run the JavaScript tests; a recording selects the recorded tests. Six test files that read the application's files as text run with every selection. Documentation and the gates' own settings select nothing but those six. When you add a test that reads a file of the application, or renders a page from a folder that the rules do not name, add it there.

**What the selection does not catch.** It is a check for the way, not the gate.

- A test that reads a file of the application as text, renders a template, starts another program or drives the browser depends on files that the map does not hold. What is known of that kind is in `.minitest-changed.yml`; a new test of that kind is caught only when it is added there.
- Code inside a method that runs once in a process (what is kept after the first call, the routes at the first request) counts for the test that came first in its process, which is another test in every recording. So two maps of one commit differ a little: 48 and 36 of some 8,390 pairs of a test file and a source file between a recording with four workers and one with one, nearly all one test file more or less among the 5 to 158 that ran the same source file. A change to such a line selects those, and can miss a test that depends on what the line set up without running anything else of the file.
- Selection is by test file and by what ran when the map was recorded: a test that would run the changed code only after your change is not selected.

Three faults that let a changed constant select too little were found when this was set up, and are mended in minitest-changed 0.0.4, which the Gemfile asks for ([#6](https://github.com/MadBomber/minitest-changed/issues/6), [#7](https://github.com/MadBomber/minitest-changed/issues/7), [#8](https://github.com/MadBomber/minitest-changed/issues/8)). A map that 0.0.3 recorded must be recorded anew.

What the JSON endpoints answer is recorded in `test/recordings` and compared whole. When an answer should have changed: `RECORD=1 bin/rails test test/controllers/api test/plugins/recorded`, then read the diff. More in [test/recordings/README.md](test/recordings/README.md) and [test/fixtures/memory/README.md](test/fixtures/memory/README.md).

### A database of your own

Two checkouts that test at the same time each need their own. `HTMSEEK_SERVICE_NAME` names it: with `htmseek3` it is `htmseek3_test` (and `htmseek3_development`). The SQLite files are in the checkout already.

```bash
HTMSEEK_SERVICE_NAME=htmseek3 RAILS_ENV=test bin/rails htmseek:database
HTMSEEK_SERVICE_NAME=htmseek3 bin/rails test
```

`HTMSEEK_DATABASE_URL`, when set, wins, and its database name has to fit the service name.

## JavaScript libraries

Vega, 3d-force-graph and float-tooltip are built from `vendor/npm/package.json` and its lock file into `vendor/javascript` by `ruby vendor/npm/build.rb`, and committed: Node is needed to update one of them, never to run, test or deploy. How to update one, and what to check afterwards: [docs/running/libraries.md](docs/running/libraries.md). `bin/rails htmseek:javascript:audit` asks npm for advisories against the lock file.

## Production

HTM asks for an encrypted connection to PostgreSQL in production; for a server without SSL end `HTMSEEK_DATABASE_URL` with `?sslmode=prefer`. `SOLID_QUEUE_IN_PUMA=1` runs the jobs inside the web server. Run one web process only: the crew's work and the caretakers' proposals live in its memory. What was tried with the Docker image is in [docs/running/operations.md](docs/running/operations.md#what-was-tried-with-docker); `config/deploy.yml` has not been tried.

What was decided along the way, and what else was possible: [DECISIONS.md](DECISIONS.md).

## License

[MIT](LICENSE). The fonts in `public/fonts` are under the Open Font License, beside them. The JavaScript libraries in `vendor/javascript` have their own licences, in `LICENSES.txt` there.
