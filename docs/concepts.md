# What is in HTMseek

Five kinds of things make up HTMseek.

![An article gives propositions, entities and tags; topics group articles](images/concepts.svg)

Article
:   A document as its source has it, with its authors and date. From PubMed it is the title and abstract of a record, with its journal. A blue dot.

Proposition
:   One fact, as a sentence that stands by itself: *"Hypoglossal stimulation has shown efficacy for obstructive sleep apnea."* A model takes about twenty from each abstract. A small grey dot. Every proposition leads back to its article.

Entity
:   A thing that is named: a disease, chemical, gene, biological process, part of the body, cell type, variant or species. An orange diamond in the graph. Other spellings and abbreviations are collected under one name, so *AD* and *Alzheimer's* are the same entity.

Tag
:   A subject label, such as *exercise therapy*. A green square. There are three sorts: **MeSH headings**, given by PubMed's indexers; tags that somebody wrote into the documents, where a source has such; and other tags, made up by the model. The robots never change the first two.

Topic
:   A group of articles that belong together, because they name the same things, share tags and have similar text. Topics are worked out, not stored: when articles arrive, they are worked out again. A topic can then change its number, its name, or some of its articles.

## Collections

Everything belongs to a **collection**: its sources, its articles, and what was read in them. What is in one is never found, linked or counted in another. The box at the top left names the open one and leads to the others. A **private** collection is seen only by who is signed in; to everybody else it does not exist.

## How an article gets in

![From a PubMed search to HTMseek](images/import.svg)

1. A **source** is a place that is read on a schedule, such as a PubMed search.
2. Articles that the collection has already are skipped, whichever source brought them.
3. A new article is stored. That takes moments, and then you find it by its words.
4. Models on your computer read it, step by step. That takes about a minute for each article; when many arrive, their turn comes later.
5. PubMed is asked for the MeSH headings. A new article often has none for some weeks, so HTMseek asks again every day.

## Lit and selected

These two are easy to mix up:

- **Lit** articles stand out in every view until you stop it. Use it to carry a group of articles from one view to another. Press ++esc++ with the drawer closed to stop it.
- **Selected** is the one thing that is open in the drawer.

## How far to trust it

| What | Where it comes from | How sure |
|---|---|---|
| Title, abstract, authors, date | PubMed | as published |
| MeSH headings | PubMed's indexers | as published |
| Propositions | a language model | good; now and then something is lost or misread |
| Entities and other tags | a language model | good; some are doubled or missing |
| Relations in [Knowledge](using/knowledge.md) | rules that read the sentences | 89 of 103 checked by hand were right; most of the others had the direction reversed |
| Topics, closeness | calculated | a way to look, not a fact |
| Answers in [Ask](using/ask.md) | a language model; a second robot checks them | read the sources |
