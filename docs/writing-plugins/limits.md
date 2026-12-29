# Not possible yet

Do not work around these inside a plugin. Say that you need them.

| What | Today |
|---|---|
| Reading more often than every 6 hours | the choices are 6 hours to a week, and **Read now** |
| A source's own first interval | `SourceInfo#every` is not used: a new source starts at *every day* |
| Watching for changes | only polling, at the intervals above |
| Trying again soon after `Unavailable` | the next try is at the source's next time |
| Links between documents | `Link`s are stored with the document; no page or graph shows them |
| Free tags | a `Term` becomes a tag only in a vocabulary that HTM has. A plugin cannot import one, and cannot add plain tags. A `:list` facet works |
| Counting a facet with `ids:` beside the results | the core counts stored values only. The plugin counts such a facet itself, as the authors plugin does |
| A facet with `ids:` for a value of more than 1,000 documents | only the first 1,000 are used, and the total is then a minimum. The authors plugin does not offer such a value |
| A view on a page of its own | the slot `:page` is accepted, but nothing draws it |
| A view in the drawer of an entity or tag | only documents have plugin views |
| `View#icon` | not used |
| A secret for each source | one environment variable for the installation |
| Settings that are decimals or lists | five types only |
| Keeping state between readings, such as ETags | only the stamp of each listed document is kept, and you are not given it back |
| Reading documents in pieces as they arrive | all new and changed documents of a reading are fetched before any is stored |
| A shared HTTP client, rate limit or `robots.txt` | each plugin does its own |
| Binary files | a document is text. There is no PDF reading |
| A supported way for a controller to read documents | the authors plugin uses core internals: `htmseek_documents`, `ResultSet` and, for its chart of teams, `data` and `result_set.dataset` |
| A plugin as a gem, with its own tests | a plugin is a folder. Its tests are in the application's `test/plugins` |
| Your own tables | the hook is there, but no plugin uses it |

## Coming in 6.2

You can write these already, and they are checked. **Those not marked "in effect" have no effect yet**: what the second column says comes with step 6.2.

| Name | What it will be for |
|---|---|
| `raise Htmseek::Skip, "no text in it"` | from `fetch`: there is nothing to keep, and it is not asked for again until its stamp differs. Until then the document fails, as with any other error |
| `Htmseek::UNCHANGED` | what `fetch` returns for a document that is as it was. **In effect:** its stamp and note are stored and its text is not compared. For a document that is not known it fails that one |
| `attached.known` | a Hash of what the source has listed before: key => `Htmseek::KnownEntry` with `stamp`, `note`, `asked_at` and `gone`. **In effect.** It is empty at the first reading, and nobody can change it |
| `Entry#note`, `Document#note` | a plain JSON value of at most 2048 bytes, such as an ETag, that you get back at the next reading. **In effect:** the note of the document comes before that of its entry, and no note leaves the one before |
| `Entry#doubt` | why you cannot say now whether it is there, in words. It is then neither fetched nor lost. Not together with `gone: true` |
| `SourceInfo#shortest` | the fewest hours between two readings, 6 unless you say otherwise. `1/12r` is 5 minutes |
| `SourceInfo#format` | how your texts are written: `:plain`, or `:markdown` to have it drawn |
| `Vocabulary#open` | `true`: terms that nobody imported become tags too. It needs a `prefix` of lower case letters, digits and `-` |
| `Facet#means` | `->(collection, value) { [stored values] }`, for a value that stands for several stored ones |
| `title` of a setting | what the pages call it, instead of its key |
| the facet key `lacks` | the core's own, for documents without a value. This one is refused from now on |
| the setting `allow_intranet` | whether sources may read addresses inside the server's own network. Only an administrator can change it |
