# HTMseek

![Atlas, his body a chromosome, carries a globe of linked knowledge](images/logo.svg){ width="200" align=right }

HTMseek reads documents from the sources you give it and draws a map of them. A source is, for example, a PubMed search. HTMseek fetches what is new by itself, works out what each document says and names, and shows how they hang together. This manual shows a collection of medical articles from PubMed.

![The Overview: each pair of chromosomes is a topic](images/overview.webp)

## What you can do with it

| If you want to… | Go to |
|---|---|
| see what the collection is about at a glance | [Overview](using/overview.md) |
| follow connections between articles, facts and terms | [Graph](using/graph.md) |
| see which drug, gene or disease is tied to which | [Knowledge](using/knowledge.md) |
| see how what you found spreads over years, journals and names | [Distributions](using/charts.md) |
| find articles, also when you don't know their words | [Search](using/search.md) |
| get an answer with sources | [Ask](using/ask.md) |
| add a source, such as a PubMed search, or pause one | [Sources](managing/sources.md) |
| tidy up what was stored | [Memory](managing/memory.md) |

New here? Take [the first tour](tour.md); it takes about ten minutes. To set up the application, start with [Installation](running/installation.md).

## Two things to know first

**It knows only what is in it.** HTMseek holds what your sources brought. From PubMed that is the abstracts that your searches found, not all of PubMed and not the full texts. Few articles about something means that your searches found few, not that few exist.

**Models did the reading.** Facts, names and answers come from language models that run on your own computer. They are mostly right and sometimes wrong. Everything leads back to its article, so check the source before you rely on a statement.

!!! warning "Not medical advice"
    HTMseek helps you find and read research. It does not replace a professional's judgement.

## Who may do what

Anyone who can open the page can look around, search, and ask a few questions an hour. Managing sources, looking after the memory, and keeping or removing answers needs an [account](managing/accounts.md).
