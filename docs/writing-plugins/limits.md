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
| A view in the drawer of an entity, tag or topic | only documents have plugin views |
| `View#icon` | not used |
| A secret for each source | one environment variable for the installation |
| Settings that are decimals or lists | five types only |
| Keeping state between readings, such as ETags | only the stamp of each listed document is kept, and you are not given it back |
| Reading documents in pieces as they arrive | all new and changed documents of a reading are fetched before any is stored |
| A shared HTTP client, rate limit or `robots.txt` | each plugin does its own |
| Binary files | a document is text. There is no PDF reading |
| A supported way for a controller to read documents | the authors plugin uses core internals: `htmseek_documents`, `ResultSet` and, for its chart of teams, `data` and `observatory` |
| A plugin as a gem, with its own tests | a plugin is a folder. Its tests are in the application's `test/plugins` |
| Your own tables | the hook is there, but no plugin uses it |
