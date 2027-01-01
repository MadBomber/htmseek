# Not built, or known to be broken

This page says plainly what HTMseek does not do, and which faults are known. The numbers lead to the issues, where you can see whether one is mended by now.

## How it can be run

| What | State |
|---|---|
| On your own Mac, from the source | the only way that is offered, and the one this manual describes |
| Docker | the image builds and starts, and was tried no further. Not offered yet |
| A hosted HTMseek, or a server for others | not offered |
| Other systems than macOS | not tried for this manual |

## Not built

- **Switching a plugin on and off on the Settings page.** A plugin gets in by a line of the `Gemfile`, and is left out with `HTMSEEK_PLUGINS` ([#118](https://github.com/MadBomber/htmseek/issues/118)). See [Plugins](../managing/plugins.md#installing-a-plugin).
- **Telling NCBI who asks.** The PubMed plugin sends no name of a tool, no e-mail address and no API key with its requests, and has no setting for them ([htmseek-pubmed #1](https://github.com/MadBomber/htmseek-pubmed/issues/1)).
- **Deleting a collection.** Make it private and remove its sources.
- **Searching or asking across collections.** Each collection is by itself.
- **Changing the domain of a collection.** It is chosen when the collection is made.
- **Embedding everything again after another embedding model was chosen.** There is no procedure for it.
- **Making accounts in the browser.** They are made in the Terminal, see [Accounts](../managing/accounts.md).

## Known faults

### Installing and updating

| Fault | Issue |
|---|---|
| On a new installation `bin/rails db:prepare` prints many lines about a database that does not exist, and works | [#125](https://github.com/MadBomber/htmseek/issues/125) |

### Keyboard and screen reader

| Fault | Issue |
|---|---|
| Some things can be reached with the mouse only: the bands of documents on the page of a source, names inside buttons, the robots in the drawing of the crew, the marks of a chart and the points of the graph | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| The chart in the Health part of the Memory page and a chart inside an answer have their numbers in the tooltips only, and no table | [#113](https://github.com/MadBomber/htmseek/issues/113) |

See also [Keys](../reference/keys.md).

### Search

| Fault | Issue |
|---|---|
| **Take them in** says that it can bring more documents, and not how many | [#61](https://github.com/MadBomber/htmseek/issues/61) |
| In a list where a document has one value only, *none* and a value together find nothing, where two values find the documents of either | [#87](https://github.com/MadBomber/htmseek/issues/87) |
| After a search that failed, the People panel stays dimmed, until `htmseek-authors` has its part of the cure | [#56](https://github.com/MadBomber/htmseek/issues/56) |

### Graph

| Fault | Issue |
|---|---|
| A click during which the mouse moves at all is taken for a drag and ignored | [#98](https://github.com/MadBomber/htmseek/issues/98) |
| An author appears twice, as *Author* and as *Authors* | [#125](https://github.com/MadBomber/htmseek/issues/125) |

### The drawer

| Fault | Issue |
|---|---|

### Ask

| Fault | Issue |
|---|---|
| Many statements of an answer are right and leave out a condition that the source states | [#65](https://github.com/MadBomber/htmseek/issues/65) |
| A remark of the skeptic can be shown as if it were the corrected statement. The wordings that were seen are caught, others may not be | [#64](https://github.com/MadBomber/htmseek/issues/64) |
| The browser's Back button from a first answer does not return to the form with the question | [#60](https://github.com/MadBomber/htmseek/issues/60) |

### Memory

| Fault | Issue |
|---|---|
| In a small collection beside a large one, the search for similar memories can find fewer than there are. Health says so, and tells it from a damaged index. *Similar articles* is then slower, or empty | [#66](https://github.com/MadBomber/htmseek/issues/66) |

### On a phone or a touch screen

HTMseek was built for a computer with a mouse. None of this manual was tried on a phone.

| Fault | Issue |
|---|---|
| The column that narrows a search is only in the Results tab | [#59](https://github.com/MadBomber/htmseek/issues/59) |
| The last entries of the rail, Preferences among them, are off the screen until you scroll the rail | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| A tooltip that follows the pointer appears where the mouse was last, or not at all | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| In the graph, a tap on a point is sometimes dropped, by reckoning from the code a quarter to a third of the taps | [#98](https://github.com/MadBomber/htmseek/issues/98) |
| A finger on the picture of the graph turns it, and does not scroll the page | [#98](https://github.com/MadBomber/htmseek/issues/98) |

## Not checked by anybody

The tooltips were not checked with a system pointer that was really enlarged, with a screen reader, in Safari, in Firefox or on a touch device ([#113](https://github.com/MadBomber/htmseek/issues/113)). The pictures of this manual were made in Chrome.
