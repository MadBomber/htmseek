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
| A supported way for a controller to read documents | the authors plugin uses core internals: `htmseek_documents`, `ResultSet` and, for its chart of teams, `data` and `result_set.dataset` |
| A plugin as a gem, with its own tests | a plugin is a folder. Its tests are in the application's `test/plugins` |
| Your own tables | the hook is there, but no plugin uses it |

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
