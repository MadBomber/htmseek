# Not built, or known to be broken

This page says plainly what HTMseek does not do, and which faults are known. The numbers lead to the issues, where you can see whether one is mended by now.

## How it can be run

| What | State |
|---|---|
| On your own Mac, from the source | the only way that is offered, and the one this manual describes |
| Docker | the image does not build ([#114](https://github.com/MadBomber/htmseek/issues/114)) |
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
| After an update, a page that was open can run the scripts of the old version until you reload it | [#62](https://github.com/MadBomber/htmseek/issues/62) |

### Keyboard and screen reader

| Fault | Issue |
|---|---|
| After you narrow the search with the keyboard, the focus is lost, and ++tab++ starts at the top of the page again. Seen again while this manual was written | [#55](https://github.com/MadBomber/htmseek/issues/55) |
| Some things can be reached with the mouse only: the bands of documents on the page of a source, names inside buttons, the robots in the drawing of the crew, the marks of a chart and the points of the graph | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| The chart in the Health part of the Memory page and a chart inside an answer have their numbers in the tooltips only, and no table | [#113](https://github.com/MadBomber/htmseek/issues/113) |

See also [Keys](../reference/keys.md).

### Search

| Fault | Issue |
|---|---|
| **Take them in** says that it can bring more documents, and not how many | [#61](https://github.com/MadBomber/htmseek/issues/61) |
| What is close in meaning showed only for searches whose words no document had. Whether that is meant is not settled | [#125](https://github.com/MadBomber/htmseek/issues/125) |
| In a list where a document has one value only, *none* and a value together find nothing, where two values find the documents of either | [#87](https://github.com/MadBomber/htmseek/issues/87) |
| After a search that failed, the People panel stays dimmed | [#56](https://github.com/MadBomber/htmseek/issues/56) |
| The People panel can build a search that HTMseek refuses, and a 21st step of narrowing is answered with an error | [#63](https://github.com/MadBomber/htmseek/issues/63) |
| A chart whose numbers are all the same can label its axis `0.000000` | [#110](https://github.com/MadBomber/htmseek/issues/110) |

### Graph

| Fault | Issue |
|---|---|
| A click on a point of the picture did not narrow the search when a program drove the browser. It was not tried by hand. The lists below the picture work | [#125](https://github.com/MadBomber/htmseek/issues/125) |
| A click during which the mouse moves at all is taken for a drag and ignored | [#98](https://github.com/MadBomber/htmseek/issues/98) |
| An author appears twice, as *Author* and as *Authors* | [#125](https://github.com/MadBomber/htmseek/issues/125) |

### The drawer

| Fault | Issue |
|---|---|
| **Show in graph** on a proposition leaves the proposition in the drawer, not its document | [#57](https://github.com/MadBomber/htmseek/issues/57) |
| The drawer of a tag of a source is headed *Tags tag* | [#125](https://github.com/MadBomber/htmseek/issues/125) |
| The address keeps the number of a document while the drawer shows a name, so a copied link or a reload opens the document, not the name | [#125](https://github.com/MadBomber/htmseek/issues/125) |

### Ask

| Fault | Issue |
|---|---|
| Many statements of an answer are right and leave out a condition that the source states | [#65](https://github.com/MadBomber/htmseek/issues/65) |
| A remark of the skeptic can be shown as if it were the corrected statement | [#64](https://github.com/MadBomber/htmseek/issues/64) |
| The browser's Back button from a first answer does not return to the form with the question | [#60](https://github.com/MadBomber/htmseek/issues/60) |

### Memory

| Fault | Issue |
|---|---|
| The Health part speaks of "study design" in a collection that is not medical | [#125](https://github.com/MadBomber/htmseek/issues/125) |
| In a small collection beside a large one, the search for similar memories can find fewer than there are. Health does not tell this from a damaged index, and says nothing of either. *Similar articles* is then slower, or empty | [#66](https://github.com/MadBomber/htmseek/issues/66) |

### Sources and Jobs

| Fault | Issue |
|---|---|
| When forgetting the documents that are gone from a source fails or is never started, the page of the source does not say so | [#77](https://github.com/MadBomber/htmseek/issues/77) |
| The exact times on the Jobs page are partly in UTC and partly in your own time zone | [#125](https://github.com/MadBomber/htmseek/issues/125) |

### On a phone or a touch screen

HTMseek was built for a computer with a mouse. None of this manual was tried on a phone.

| Fault | Issue |
|---|---|
| The tables of Sources and Collections and the list of the caretakers are wider than the screen | [#58](https://github.com/MadBomber/htmseek/issues/58) |
| The column that narrows a search is only in the Results tab | [#59](https://github.com/MadBomber/htmseek/issues/59) |
| The last entries of the rail, Preferences among them, are off the screen until you scroll the rail | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| A tooltip that follows the pointer appears where the mouse was last, or not at all | [#113](https://github.com/MadBomber/htmseek/issues/113) |
| In the graph, a tap on a point is sometimes dropped, by reckoning from the code a quarter to a third of the taps | [#98](https://github.com/MadBomber/htmseek/issues/98) |
| A finger on the picture of the graph turns it, and does not scroll the page | [#98](https://github.com/MadBomber/htmseek/issues/98) |

## Not checked by anybody

The tooltips were not checked with a system pointer that was really enlarged, with a screen reader, in Safari, in Firefox or on a touch device ([#113](https://github.com/MadBomber/htmseek/issues/113)). The pictures of this manual were made in Chrome.
