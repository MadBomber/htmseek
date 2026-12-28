# Recordings

What every JSON endpoint answers, asked as the views ask it, one file for each question. The tests in `test/plugins/recorded` and `test/controllers/api/*_recorded_test.rb` ask again and compare the whole answer. They need no model and no network.

| Folder | View | Test |
|---|---|---|
| `htmseek`, `graph`, `things`, `observatory`, `knowledge`, `authors`, `errors` | overview, palette, graph, drawer, observatory, knowledge, authors | `views_recorded_test.rb` |
| `search` | Search | `search_recorded_test.rb` |
| `ask` | Ask | `ask_recorded_test.rb` |
| `memory` | Memory | `memory_recorded_test.rb` |
| `empty` | all of them, before the first article | `empty_recorded_test.rb` |

A file has the request, the status, the type and the body. A stream is the list of its events; in `ask`, one list for each robot, because three of them work side by side.

## Record again

When a test says that an answer is not as recorded, it lists what changed. If it should have:

```bash
RECORD=1 bin/rails test test/controllers/api test/plugins/recorded                  # all
RECORD=1 bin/rails test test/controllers/api test/plugins/recorded -n /knowledge/   # some, by name
git diff test/recordings                                             # read it: this is the change in behaviour
```

After a new fixture everything has to be recorded again. A file that no test asks for any more fails `recordings_test.rb`; delete it.

## A new endpoint

One line in one of the tests, then record: `recorded "folder/name", "/api/path?with=parameters"`. `recordings_test.rb` fails while a route under `/api` has no recording. A test that writes to the memory goes into a class with `changes_memory`, which gets a fresh fixture for each test.

## What is not compared

- `ms`, `seconds`, `at` of the crew's events (seconds since the start), and `bytes` and `indexes` of the tables: they are recorded as `<varies>`.
- The names of pages and proposals that are made by chance, and the database's name: `<page>`, `<proposal>`, `<database>`.
- The places on the map of meanings, `x` and `y`, and how `faithful` it is. A last bit that differs, as between macOS and Linux, leads to another map. A test of its own looks at them.
- Two decimal numbers are the same when they are not more than 0.0011 apart.

The database has to order names as a dictionary does (`en_US.UTF-8`, the default of PostgreSQL's images and of Homebrew), not by their bytes (`C`).

Everything else is made to stay the same: the clock stands at `MemoryFixture::NOW`, times are UTC, a vector search looks at all vectors (`enable_indexscan=off`), and `StableSorting` keeps equal things in their order. The models are scripts: `FakeModels` for the search, `ScriptedCrew` for the crew, `CaretakersAtWork` for the caretakers.
