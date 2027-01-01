# Not built, or known to be broken

This page says plainly what HTMseek does not do, and which faults are known. The numbers lead to the issues, where you can see whether one is mended by now.

## How it can be run

| What | State |
|---|---|
| On your own Mac, from the source | the only way that is offered, and the one this manual describes |
| Docker | not offered yet. The image runs, and [little was tried](operations.md#what-was-tried-with-docker) with it |
| A hosted HTMseek, or a server for others | not offered |
| Other systems than macOS | not tried for this manual |

## Not built

- **Switching a plugin on and off on the Settings page.** None is planned: a plugin that is installed is on. It gets in by a line of the `Gemfile`, and can be left out with `HTMSEEK_PLUGINS`. See [Plugins](../managing/plugins.md#installing-a-plugin).
- **Telling NCBI who asks.** The PubMed plugin sends no name of a tool, no e-mail address and no API key with its requests, and has no setting for them ([htmseek-pubmed #1](https://github.com/MadBomber/htmseek-pubmed/issues/1)).
- **Deleting a collection.** Make it private and remove its sources.
- **Searching or asking across collections.** Each collection is by itself.
- **Changing the domain of a collection.** It is chosen when the collection is made.
- **Embedding everything again after another embedding model was chosen.** There is no procedure for it.
- **Making accounts in the browser.** They are made in the Terminal, see [Accounts](../managing/accounts.md).

## Known faults

### Keyboard and screen reader

The marks of a chart and the points of the graph cannot be reached with the keyboard. What they say can: every chart has its numbers as a table, and the lists below the picture of the graph hold everything that is drawn. The small bars of years, above the column and in the drawer, say their numbers to a mouse, a finger and a screen reader, and not to who sees them and uses the keyboard.

See also [Keys](../reference/keys.md).

### Ask

Some statements of an answer are right and leave out something that the source states. The skeptic completes about half of these, mostly those that tell only what a study did. Of those that tell one side of a result it misses more. Read the source before you rely on a statement.

| Fault | Issue |
|---|---|
| A question such as "How many articles are about …?" is sometimes answered with "The memory does not answer this", though the numbers are there. Ask again, or look in Distributions | [#163](https://github.com/MadBomber/htmseek/issues/163) |

### Memory

| Fault | Issue |
|---|---|
| In a small collection beside a large one, the search for similar memories can find fewer than there are. Health says so, and tells it from a damaged index. *Similar articles* is then slower, or empty | [#66](https://github.com/MadBomber/htmseek/issues/66) |

## Not checked by anybody

The tooltips were not checked with a system pointer that was really enlarged, with VoiceOver or another screen reader that speaks, in Safari, or on a real phone or touch screen. Tried were Chrome, with touches that the browser makes itself and with what it hands to a screen reader, and, for the tooltips of a search, a chart and Preferences, Firefox 162. The pictures of this manual were made in Chrome.
