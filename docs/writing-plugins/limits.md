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
| Keeping state between readings, such as ETags | only the stamp of each listed document is kept, and you are not given it back: `note` and `attached.known` are declared, and the core keeps and fills neither, see below |
| Reading documents in pieces as they arrive | all new and changed documents of a reading are fetched before any is stored |
| A proxy for requests | `Htmseek::Http` asks every server directly, and takes none from the environment (`https_proxy`). A setting for a proxy for named hosts may come |
| Binary files | a document is text. There is no PDF reading |
| A plugin as a gem, with its own tests | a plugin is a folder. Its own tests are in the application's `test/plugins/<name>`, and name nothing of the core that is not public. The tests of the application with the plugin installed (reading through the jobs, what the pages say) are in `test/plugins/installed/<name>`: they name the core freely, and stay with the application. A test of an endpoint still needs the application's `test/support` |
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

The test reads your own tests as well (`test/plugins/<name>`), which go with your plugin when it is a gem; they may name `Htmseek::Contracts` beside the list. It cannot see what you reach without naming it: a method of the controller that the list does not name (`result_set`, `query`, `data`), a method of `collection` beyond `slug` and `name`, a global of the page, an address of the core's own endpoints. These are not public either.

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

This one has no effect yet:

| Name | What it will be for |
|---|---|
| `title` of a setting | what the pages call it, instead of its key |
