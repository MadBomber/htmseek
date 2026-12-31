# Not possible yet

Do not work around these inside a plugin. Say that you need them.

| What | Today |
|---|---|
| Reading more often than every 5 minutes | the choices are 5 minutes to a week, from your `SourceInfo#shortest` on (6 hours unless you say otherwise), and **Read now** |
| Watching for changes | only polling, at the intervals above |
| Trying again soon after `Unavailable` | the next try is at the source's next time |
| Plain tags | a `Term` becomes a tag in a vocabulary that HTM has, or in an [open vocabulary](sources.md#vocabularies) of your own. A plugin cannot import a vocabulary, and cannot add a tag outside its prefix |
| Counting a facet with `ids:` beside the results | the core counts stored values only. The plugin counts such a facet itself, as the authors plugin does |
| A facet with `ids:` for a value of more than 1,000 documents | only the first 1,000 are used, and the total is then a minimum. Say `means:` where stored values can say it: HTM then counts all. The authors plugin does so for names, and does not offer an institution of that size |
| A view on a page of its own | the slot `:page` is accepted, but nothing draws it |
| A view in the drawer of an entity or tag | only documents have plugin views |
| `View#icon` | not used |
| A secret for each source | one environment variable for the installation |
| Settings that are decimals or lists | five types only |
| Reading documents in pieces as they arrive | all new and changed documents of a reading are fetched before any is stored |
| A proxy for requests | `Htmseek::Http` asks every server directly, and takes none from the environment (`https_proxy`). A setting for a proxy for named hosts may come |
| Binary files | a document is text. The core reads no other format: a plugin makes text of a file itself, as the files plugin does of a PDF with the program `pdftotext` |
| Your own tables | the hook is there, but no plugin uses it |

## What a plugin may not touch

What is not on [the list](api.md) is the core's own. It may change in any release, without a word, and a plugin that is a gem would break. A test reads every plugin and fails for each of these, see [testing](testing.md#the-names-a-plugin-uses):

| What | Instead |
|---|---|
| A constant of `lib/htmseek` or `app/` that the list does not name: `Htmseek::ResultSet`, `Htmseek::Query` and its `Filter`, `Htmseek::Matching`, `Htmseek::Dataset`, `Htmseek::Memory`, `Htmseek::PerCollection`, `Htmseek::Registry`, `Narrowed`, `Api::BaseController` | `search` in a controller, `Htmseek::Library` elsewhere |
| A model: `::Document`, `::Collection`, `::Source`, `::Version`, `::Listing`, `::Reading`, `::Enrichment` | hand over values; `library.cards(ids)` and `library.people` read; `Htmseek::Adopting` writes what was there before |
| A database: `HTM`, `HTM.db`, `Sequel`, `ActiveRecord`, `PG`, `SQLite3` | the same. A file from before is read with `Htmseek::Adopting::OldFile` |
| A table that is not yours: the core's (`htmseek_documents` and the others, and the sequences of their numbers), named anywhere; HTM's (`nodes`, `tags`, `node_tags` and the others) and the application's (`users`, `sessions`), in what reads as a statement | your own tables have your prefix |
| Opening a class or module of the core to change it | ask for a hook |
| Of the module `Htmseek`, anything but `register`: `Htmseek.registry` | what you registered you have yourself |
| The core's own settings: `Htmseek::Settings.section("core")` | `search.column_values`; a section of your own |
| A script of `public/js` other than `/js/plugin.js`: `/js/ui.js`, `/js/state.js`, `/js/query.js`, `/js/api.js`, `/js/observatory/...`, and anything under `/vendor` | what `/js/plugin.js` exports, and what `mount` is given |
| A script of another plugin | ask for its extension by name |
| A path from your script that leaves your own files: `../../js/ui.js` | the same: `/js/plugin.js` |
| Another plugin's name for what you keep, and another plugin's collection for what you adopt | `Htmseek::Library.of(collection, plugin: "yours")`; a namespace and a kind of your own |
| In a controller, the ways of the core's own controllers to the documents: `result_set`, `unless_known`, `about_set`, `query` | `search` and `answer`. Those four are counted against a visitor all the same, so nothing is gained |

The test reads your own tests as well, the folder `test/` of your gem; they may name `Htmseek::Contracts` beside the list. It cannot see what you reach without naming it: a method of the controller that the list does not name (`result_set`, `query`, `data`), a method of `collection` beyond `slug` and `name`, a global of the page, an address of the core's own endpoints. These are not public either.

The table rule reads texts, so it can be wrong about a sentence. It lets through "Could not update feeds", "Create a list of names from articles of this author" and "Select the articles from feeds you trust": a statement needs its shape (`select ... from <table>` with nothing but a statement after it, `update <table> set`, `insert into <table> (`, `delete from <table>`). A label that is exactly a statement, such as "Delete from tags", fails; word it otherwise.

## Declared ahead

You can write all of these, and they are checked. Some work, and some have no effect yet.

These work:

| Name | What it does |
|---|---|
| `raise Htmseek::Skip, "no text in it"` | from `fetch`: there is nothing to keep. The document does not count as failed, the reason is kept with it, and it is not asked for again until its stamp differs. A document that was read before keeps its text. With `keep: false` (`raise Htmseek::Skip.new("it is empty now", keep: false)`) it counts as deleted there |
| `attached.known` | a Hash of what the source has listed before: key => `Htmseek::KnownEntry` with `stamp`, `note`, `asked_at` and `gone`. It is empty at the first reading, and nobody can change it |
| `Entry#note`, `Document#note` | a plain JSON value of at most 2048 bytes, such as an ETag, that you get back in `attached.known` at the next reading. The note of the document comes before that of its entry. A document that you return from `fetch` has the note you give then, also none; for `UNCHANGED`, and for an entry that is not fetched, no note leaves the one before |
| `Htmseek::UNCHANGED` | what `fetch` returns for a document that is as it was: its stamp and the note of its entry are stored, and its text is not compared. For a document that is not known it fails that one |
| `Entry#doubt` | why you cannot say now whether it is there, in words. It is then neither fetched nor lost. Not together with `gone: true` |
| `SourceInfo#shortest` | the fewest hours between two readings that can be chosen, 6 unless you say otherwise, and never less than 5 minutes. `1/12r` is 5 minutes |
| `SourceInfo#every` | the hours between two readings of a new source, 24 unless you say otherwise; never less than `shortest` |
| `Facet#means` | `->(collection, value) { [stored values] }`, for a value that stands for several stored ones |
| the facet key `lacks` | the core's own, for documents without a value. A facet of yours with this key is refused |

This one has only a part of its effect yet:

| Name | What it does, and does not |
|---|---|
| `title` of a setting | the form of a source shows it, under *For this source only*. The Settings page still calls a setting by its key |

## Known gaps

What a writer of a plugin gem meets today, each with its issue. None of them is yours to work around in a plugin.

| Gap | Issue |
|---|---|
| **Installing.** A plugin is a line in HTMseek's own `Gemfile` and `bundle install`. Finding installed plugin gems and switching them on in the settings is planned and not built | [118](https://github.com/MadBomber/htmseek/issues/118) |
| **Tests that need the application** (an endpoint, a reading through the jobs, a browser) have no place in a gem: they are in the application's `test/plugins/installed/<name>`, which only the plugins that come with HTMseek have. A source from elsewhere also has no set unless its name is added to a list in the application | [118](https://github.com/MadBomber/htmseek/issues/118) |
| **Tooltips.** `/js/plugin.js` does not export the application's tooltips, so a view has only the browser's `title`. The authors plugin has four | [113](https://github.com/MadBomber/htmseek/issues/113), point 3 |
| **A plugin that needs another.** Only `require "htmseek/<name>"` of a missing plugin gets the message that names what to install; a deeper path gives a plain `LoadError`. A misspelt `require "htmseek/…"` of a part of the core gets that message wrongly. The core's `lib` comes first where Ruby looks, so a plugin named like a part of the core (`http`, `graph`, `health`, `reader`, `settings`, `query`, `memory`) would load the core's file. A cycle of needs is not refused | [96](https://github.com/MadBomber/htmseek/issues/96) |
| **The contract's refusal of a database** covers `HTM.new` and `HTM.db` for code that loads HTM later, but not a connection that such code opens by itself (`Sequel.connect`), and not every nesting of threads. A plugin's own tests load no application, so there it is not stopped; the names test still fails for the name | [120](https://github.com/MadBomber/htmseek/issues/120) |
| **The rules for a plugin's files** read the folders `lib`, `app`, `config` and `public` of a plugin gem of the bundle. Not read: a folder of another name that `plugin.assets` serves, `.mjs` files, and a plugin that is loaded from a folder without a gem of its name in the bundle. Nothing checks that a plugin serves files below its own name only. The check of the package is skipped where there is no git, and does not notice a kind of file that the gemspec's list leaves out | [122](https://github.com/MadBomber/htmseek/issues/122) |
| **Tests in a browser in a gem's CI.** The runner's Chrome cannot draw the application's pages, so they are skipped there | [122](https://github.com/MadBomber/htmseek/issues/122), point 6 |
