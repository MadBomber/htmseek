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
- **Deleting a collection.** Make it private and remove its sources.
- **Searching or asking across collections.** Each collection is by itself.
- **Changing the domain of a collection.** It is chosen when the collection is made.
- **Embedding everything again after another embedding model was chosen.** There is no procedure for it.
- **Making accounts in the browser.** They are made in the Terminal, see [Accounts](../managing/accounts.md).

## Known faults

### Keyboard

| Fault | Issue |
|---|---|
| After you narrow the search with the keyboard, the focus is lost, and ++tab++ starts at the top of the page again | [#55](https://github.com/MadBomber/htmseek/issues/55) |

This was seen again while this manual was written. See also [Keys](../reference/keys.md).

### Pages

| Fault | Issue |
|---|---|
| A chart whose numbers are all the same can label its axis `0.000000` | [#110](https://github.com/MadBomber/htmseek/issues/110) |
| **Show in graph** on a proposition leaves the proposition in the drawer, not its document | [#57](https://github.com/MadBomber/htmseek/issues/57) |
| The browser's Back button from a first answer does not return to the form with the question | [#60](https://github.com/MadBomber/htmseek/issues/60) |
| **Take them in** says that it can bring more documents, and not how many | [#61](https://github.com/MadBomber/htmseek/issues/61) |
| After a search that failed, the People panel stays dimmed | [#56](https://github.com/MadBomber/htmseek/issues/56) |
| The People panel can build a search that HTMseek refuses, and a 21st step of narrowing is answered with an error | [#63](https://github.com/MadBomber/htmseek/issues/63) |

### On a phone

| Fault | Issue |
|---|---|
| The tables of Sources and Collections and the list of the caretakers are wider than the screen | [#58](https://github.com/MadBomber/htmseek/issues/58) |
| The column that narrows a search is only in the Results tab | [#59](https://github.com/MadBomber/htmseek/issues/59) |

### Sources

| Fault | Issue |
|---|---|
| When forgetting the documents that are gone from a source fails or is never started, the page of the source does not say so | [#77](https://github.com/MadBomber/htmseek/issues/77) |

### Answers

| Fault | Issue |
|---|---|
| Many statements of an answer are right and leave out a condition that the source states | [#65](https://github.com/MadBomber/htmseek/issues/65) |
| A remark of the skeptic can be shown as if it were the corrected statement | [#64](https://github.com/MadBomber/htmseek/issues/64) |

## Seen while this manual was written, without an issue yet

- `bin/rails db:prepare` prints error lines about a missing database on a new installation, and works.
- The exact times on the Jobs page are partly in UTC and partly in your own time zone.
- The drawer of a tag of a source is headed *Tags tag*.
- The Health part of the Memory page speaks of "study design" in a collection that is not medical.
- An author appears twice in the graph, as *Author* and as *Authors*.
