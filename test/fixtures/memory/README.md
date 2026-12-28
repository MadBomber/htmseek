# The tests' memory

43 real PubMed articles about Down syndrome (leukemia, exercise, screening, knee pain, sleep apnea) with what HTM and its models made of them: propositions, entities, tags, MeSH headings, authority records, relationships and embeddings. PubMed's records are public. Times of storage, robots, searches and notes are invented.

One file for each table: the first line names the columns, every other line is a row. An embedding is one byte for each number, in base64.

## Load it

Every test run does. By hand, into a database of your own:

```bash
export HTMSEEK_SERVICE_NAME=htmseek3                     # the database is htmseek3_test
RAILS_ENV=test bin/rails htmseek:database                # creates it, once
RAILS_ENV=test bin/rails htmseek:fixture:load            # REPLACE=1 also when it holds other memories: they are deleted
```

A database made by an older htm is migrated first. In a test: `MemoryFixture.new.load!`. It only ever empties a database whose name ends in `_test`, and without `replace` only one that is empty or holds the fixture. What a test leaves in it otherwise has to go: roll it back, or load again.

The articles are the documents of the collection "Down syndrome research" (`htmseek_*.jsonl`), without a source. No plugin is needed to load them: where the collection's domain is not installed, it gets another: the tests' "ward", or the core's "general". `FeedFixture.load!(collection)` makes the three of `test/fixtures/feeds.json`, with these articles in them, inside the test's transaction.

## Make it anew

After HTM changed its tables, or to add an article: put its number in `pmids.txt`, and

```bash
bin/rails htmseek:fixture:cut FROM=postgresql://localhost/htmseek_development     # any filled memory that has the collection; it is only read
RECORD=1 bin/rails test test/controllers/api test/plugins/recorded
```

The same memory gives the same files. `MemorySlice` says what is left out. The filled memory needs authors' affiliations and authority records, which `htm_pubmed` does not have. Without a filled memory at hand, a new column with a default needs nothing, and a renamed one is an edit of the first line of its file.
