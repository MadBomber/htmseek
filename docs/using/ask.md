# Ask

Ask a question in plain language. Six robots read the documents that match your [search](search.md), write an answer with sources, and check it.

![An answer and what it rests on](../images/ask.webp)

Ask is a tab of the search, and **Ask** in the rail leads to it: from a search with what that search found, from any other page for a question about the whole collection. Type the question and press ++enter++, or **Ask the crew**. It takes one to two minutes, and you can read along while they work. If you go elsewhere, the crew goes on; open Ask again to see it.

## What the crew reads

The crew reads only what matches. The line below the question field says how much that is.

- **Nothing narrows the search:** the whole collection.
- **Something does:** only those documents. The crew finds, counts and cites nothing else, and shows no answer kept earlier that rests on anything else, or that counted other documents. Of more than 1,000 it reads 1,000, and the line says which: the best matches for your words, or without words the newest, whatever the results are sorted by. Where some documents have no date it says only "the first", as nobody knows which are the newest.

Below are questions to start from, made of the names that come up most often in these documents.

The page of an answer says what it was asked of, with a link to those documents. Its address holds the search and the answer, so you can copy it.

## The crew

![How the six robots work together](../images/crew.svg)

| Robot | Does |
|---|---|
| Planner | turns the question into searches |
| Librarian | finds texts and chooses what the writer reads |
| Cataloguer | looks up the named things: diseases, drugs and genes in medical texts |
| Analyst | draws a chart when numbers help |
| Writer | answers from what was found, and cites it |
| Skeptic | holds each statement against its source |

They know only what is in HTMseek. How they speak, and what they look up, comes from the domain of the collection.

A long document counts as one source. The crew reads the passages that were found in it, and never more than about 8,000 characters of it at once.

## Reading an answer

The numbers are sources. Hold the pointer over one to see the sentence; click it to open the article. The line under the question says how many statements were checked and supported.

A statement without a remark was found to be supported. Others say so:

| Remark | Means |
|---|---|
| *corrected* | it was wrong or went too far; the skeptic put it right and checked again |
| *partly supported* | the sources say it only in part |
| *not checked* | nobody checked it: read the source yourself |

Click the remark for the reason. Statements that didn't hold up at all are taken out; you find them struck through at the end of the answer.

!!! warning "Supported is not the same as true"
    The check compares a statement with the text it cites. It doesn't judge whether the study was good, or whether other studies disagree.

**The memory has no answer to this** is a normal result. It means that your collection doesn't cover the question; what comes nearest is listed. Another [source](../managing/sources.md) may help.

## Good questions

- Ask one thing: *Does speech therapy help people with Down syndrome?*
- Name what you mean: *cytarabine in children*, not *the drug*.
- Ask for a count to get a chart: *How did the number of articles about exercise change over the years?*

To go on, use **Ask more about this** below the answer. The crew then knows what came before.

## Afterwards

- **Copy as Markdown** copies the answer with its references.
- **Keep only the … cited** narrows the search to them, and **See them in the graph** does the same in the graph. A mark in a chart narrows, too. Back returns to the answer.
- **Keep this answer** stores the supported statements in the memory. The crew shows them beside later questions on the subject, but never as a source. Pressing again lets it go. This needs an account.
- **Earlier questions**, below the field, lists what was asked before; **×** there removes one, which needs an account.

## Limits

The crew takes one question at a time. If it is busy with one of yours, you can watch it or stop it. If it is busy with someone else's, try again in a minute or two; with an account you can stop that too. While an administrator holds the work of the models, the crew takes no new questions and says so. Without an account you have five questions an hour, unless the [settings](../running/settings.md) say otherwise, and you see only your own answers and those that were kept. Signing out makes the browser forget which questions were asked with it.
