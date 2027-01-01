# What is in HTMseek

![A collection has sources. A reading of a source brings documents. From each document the models take propositions, entities and tags.](images/concepts.svg)

## Collection

A collection is the documents gathered on one subject. You are always in one of them, and its name is at the top of the page.

Collections are sealed off from each other. What is in one is never found, counted or drawn in another. A search and a question to the crew are about one collection.

A collection is **private** or **public**. A private one is seen only by who is signed in. A public one can be read by everybody who can reach your HTMseek.

Each collection has one **domain**, chosen when it is made and never changed.

## Domain

The domain says how the documents of a collection are read: which kinds of names the models look for, and how the crew speaks.

The core brings one domain, **General**. It looks for people, organizations, places, products and events. The plugin `htmseek-biomedical` brings a second one for medical texts; see its [manual](https://github.com/MadBomber/htmseek-biomedical/blob/main/docs/manual.md).

## Source

A source is a place that a collection is filled from: one folder, one website, one saved search. A collection can have several sources, of any kind. What the `htm` command wrote can be one as well, see [Memories of the htm command](managing/sources.md#memories-of-the-htm-command).

Which kinds there are depends on the plugins. The core has none of its own. See [Plugins](managing/plugins.md).

## Reading

A reading is one look at a source. HTMseek does it on a schedule that you choose for each source, and whenever you press **Read now**.

![A reading lists what the source has. A known document is skipped; a new one is stored and then worked on by the models.](images/reading.svg)

A reading compares what the source has with what the collection knows:

- a **new** document is stored;
- a document that is **already here** is skipped;
- a **changed** document is read again;
- a document that is **gone** from the source is kept or forgotten, as the source's settings say.

The result of each reading is written on the page of the source: *20 documents: 4 new, 16 already here*.

## Document

A document is one thing a source brought: a file, a page, a record. It has a title, its text, and often a date and an author.

The pages of a collection in the General domain call it a *document* in most places and an *article* in the drawer. Both mean the same.

A document of up to 8,000 characters is kept in one piece. A longer one is cut into smaller pieces, and the models work on each piece: a note of 9,800 characters became 11 pieces. In a search it is still one result, and the line under its title says which part matched: *part 1 of 11*.

## What the models take from a document

After a document is stored, models on your computer work on it in steps. The Sources and Jobs pages name the steps.

| Step | What it makes | What you get from it |
|---|---|---|
| Embedding | numbers that stand for the meaning of the text | the search by meaning, and *Similar articles* |
| Tags | tags | narrowing by subject |
| Propositions | propositions | the statements in the drawer, and what the crew cites |
| Entities | entities | narrowing by name, the graph |
| Relationships | links between texts that are alike | *Similar articles* and *Similar propositions* |

### Proposition

A proposition is one statement from a document, written as a sentence that stands by itself: *"The compost rows at the Fernley Compost Works reach seventy degrees."* A model writes them. A short note gives about nine.

Every proposition leads back to its document.

### Entity

An entity is a thing that is named: in the General domain a person, an organization, a place, a product or an event. The column beside a search has a list for each kind.

Models miss names, and sometimes file one under the wrong kind.

### Tag

A tag says what a document is about. There are two sorts, and a document's drawer keeps them apart:

- tags that a **source** brought, such as the `tags` that somebody wrote at the head of a note. The search has a list for them;
- **other tags**, which a model made up. They form a tree, such as `gardening:composting:hot-heap`.

## How far to trust it

| What | Where it comes from | How sure |
|---|---|---|
| Title, text, date, author | the source | as the source has it |
| Tags of a source | the source | as the source has it |
| Propositions | a language model | mostly right; now and then something is lost or misread |
| Entities and other tags | a language model | mostly right; some are doubled or missing |
| What lies close together in the graph | calculated | a way to look, not a fact |
| Answers in [Ask](using/ask.md) | a language model; a second robot checks each statement against its source | read the sources |

[What a text can do](managing/text-is-data.md) says what happens when a document is written to mislead the models.
